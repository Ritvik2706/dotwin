# Compiles MotionWM's shaders with the compiler that comes with Windows, for the
# cross-build in WSL (build.sh). -Source: src\render\compositor. Prints nothing.
param([Parameter(Mandatory)][string]$Source, [Parameter(Mandatory)][string]$Out)
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
[ComImport, Guid("8BA5FB08-5195-40e2-AC58-0D989C3A0102"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IBlob { [PreserveSig] IntPtr Data(); [PreserveSig] UIntPtr Size(); }
public static class Fxc {
    [DllImport("d3dcompiler_47.dll")] static extern int D3DCompile(byte[] src, UIntPtr size, [MarshalAs(UnmanagedType.LPStr)] string name, IntPtr defines, IntPtr include,
        [MarshalAs(UnmanagedType.LPStr)] string entry, [MarshalAs(UnmanagedType.LPStr)] string model, uint flags, uint effect, out IBlob code, out IBlob messages);
    static byte[] Take(IBlob b) { if (b == null) return new byte[0]; var a = new byte[(int)b.Size()]; Marshal.Copy(b.Data(), a, 0, a.Length); return a; }
    public static byte[] Compile(byte[] src, string name, string entry, string model) {
        IBlob code, messages;
        int hr = D3DCompile(src, (UIntPtr)src.Length, name, IntPtr.Zero, IntPtr.Zero, entry, model, 1u << 15, 0, out code, out messages);
        if (hr < 0) throw new Exception(name + ": " + System.Text.Encoding.ASCII.GetString(Take(messages)));
        return Take(code);
    }
}
'@
foreach ($s in @(
    @('validation\grid.hlsl', 'CSMain', 'cs_5_0'),
    @('validation\page.hlsl', 'FromTop', 'cs_5_0'),
    @('validation\page.hlsl', 'FromBelow', 'cs_5_0'),
    @('capture\solid.hlsl', 'VSMain', 'vs_5_0'),
    @('capture\solid.hlsl', 'PSMain', 'ps_5_0')
)) {
    $path = Join-Path $Source $s[0]
    $code = [Fxc]::Compile([IO.File]::ReadAllBytes($path), $s[0], $s[1], $s[2])
    $stem = [IO.Path]::GetFileNameWithoutExtension($path)
    [IO.File]::WriteAllBytes((Join-Path $Out "$stem.$($s[1]).cso"), $code)
}
