# Case File 2: Lockbypass

Threadcount Software's build team did the responsible thing: they
added a lockfile with pinned versions and sha256 hashes for every
dependency, the exact fix the Case File 1 audit recommended.

Nobody checked that the installer actually *uses* the hash field it
parses. It reads `entry['sha256']` into a variable, and then that
variable is never compared to anything — the installer fetches
whatever sits at the entry's URL and runs it unconditionally. The
artifact store serving that URL doesn't check who's writing to it
either.

The audit note: "A lock only works if someone checks the key. We
printed the key on a sticky note and called it done." Case File 3 is
next.
