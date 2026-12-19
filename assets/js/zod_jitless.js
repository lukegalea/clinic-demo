// The browser CSP has no 'unsafe-eval'. zod 4 probes `new Function` once and
// the browser reports a CSP violation; jitless skips the probe. Must be
// imported before any @a2ui/* module.
import {z} from "zod"
z.config({jitless: true})
