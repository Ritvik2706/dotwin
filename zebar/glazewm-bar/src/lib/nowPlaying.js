import { useEffect, useState } from 'react';
import { runScript, spawnScript } from './commands.js';

/**
 * The current Windows media session: { title, artist, isPlaying }, or null.
 *
 * Comes from scripts/media.ps1 rather than Zebar's media provider, which
 * corrupts zebar.exe's heap (0xc0000374, Zebar 3.3.1) and crashes the bar every
 * few days. Don't add `media` back to providers.js until that's fixed upstream.
 */
const RESTART_MS = 5_000;

export function useNowPlaying() {
    const [session, setSession] = useState(null);

    useEffect(() => {
        let stopped = false;
        let timer;
        const restart = () => {
            if (stopped) return;
            setSession(null);
            clearTimeout(timer);
            timer = setTimeout(watch, RESTART_MS);
        };
        const watch = async () => {
            try {
                const process = await spawnScript('media', 'watch');
                process.onStdout(line => {
                    if (stopped || !line.trim()) return;
                    try {
                        setSession(JSON.parse(line));
                    } catch (err) {
                        console.error('media.ps1: bad line', line, err);
                    }
                });
                process.onExit(restart);
            } catch (err) {
                console.error('media.ps1 failed to start', err);
                restart();
            }
        };
        watch();
        // The script itself quits once a newer one starts or Zebar exits.
        return () => { stopped = true; clearTimeout(timer); };
    }, []);

    return session;
}

/** action: 'toggle' | 'next' | 'previous' */
export function controlMedia(action) {
    runScript('media', action).catch(err => console.error(`media ${action} failed`, err));
}
