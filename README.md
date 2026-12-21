# Crateline — Lockbypass

![banner](banner.jpeg)

**Difficulty: Beginner tier.** The second box of **Crateline**, a new
8-tier game about software supply-chain and SCA security — telling
one escalating case file against "Threadcount Software."

This box: `threadcount.lock` pins exact versions **and** sha256
hashes for every dependency, but the installer parses the hash field
and never actually compares it to anything — it just fetches a
predictable URL and runs whatever is there. The artifact-store upload
endpoint has no auth either, so overwriting that URL really does get
your own install script executed as the real `build-runner` OS
account on the next build. From there: a leaked deploy credential, an
SSH foothold, and a `sudo tar` GTFOBins (`--checkpoint-action=exec`)
privilege escalation to root. 10 real flags, no decoys.

## Running it

This box is built and provisioned per-team by
[ctf-orchestrator](https://github.com/A3lxq/CTF-orchestrator) (Docker
or Kubernetes backend) — this repo holds the box's own source which
the orchestrator pulls in as a git submodule under its own
`boxes-src/crateline-beginner-lockbypass/`.

To build and run it standalone for testing:
```bash
cd docker
docker build -t ctf-boxes/crateline-beginner-lockbypass:latest .
docker run -d -e CTF_SECRET=<any-string> -p 22:22 -p 8000:8000 \
    ctf-boxes/crateline-beginner-lockbypass:latest
```

## More

- [`STORY.md`](STORY.md) — the in-universe case file
