# CLAUDE.md

- Use `uv` for all Python tooling (`uv run tox`, `uv run pytest`, `uv sync`, `uv build`) — never `pip`, `python -m pip`, or bare tool invocations.
- Always use `uv sync --locked` (CI and Dockerfile) — verifies lockfile is consistent with `pyproject.toml`; never `--frozen`.
- Docker builds require `--build-arg APP_IMAGE_VERSION=<version>` for correct versioning; omitting it defaults to `0.0.0`.
- The runtime image is `ubi10/ubi-micro`, without a package manager, uv or curl. System packages go into the `rootfs` stage (`dnf --installroot`), Python and the venv into the `python` stage. The service runs as uid 1000 and cannot write to `/app`: create a directory of its own for data or logs. Do not rely on `grep`, `sed`, `awk` or `which` at runtime. The healthcheck is the static binary of `intechcore/container-healthcheck`: it asks `/health` on `PORT`, so the service must listen on `PORT` and answer there.
- Signed commits are required (GPG enforced via git config conditional includes).
- This is a repository template. Keep code minimal and generic — do not add real Polarion integration logic or domain-specific functionality.
- Line length is 240 characters (configured in ruff) — do not reformat to shorter lengths.
