# Highway Race

Cutting up through highway traffic and escaping police chases. Built by Nafis and Abdur.

Design doc and collaboration rules: https://claude.ai/artifact/KeCQnfLeXvbH6zBR8L55px

## Setup

```bash
rokit install
selene generate-roblox-std
```

## Workflow

- `main` is what's synced to the live place. Only Nafis runs `rojo serve` against the live Team Create place.
- Abdur works on the `abdur` branch, in `src/Abdur/` only, and tests with Rojo on a private copy of the place.
- `src/Shared` is the shared contract, owned by Nafis. Ask for changes instead of editing it.
- Overrides are logged in `docs/conflicts.md`.

Before pushing:

```bash
stylua src
selene src
```

## License

- **Code** (`src/`, `tools/` and the project config files): [MIT](LICENSE). Use it, learn from it, build on it.
- **Art, models, sounds, place files and the game's name and look**: all rights reserved, see [ASSETS.md](ASSETS.md). Please don't re-upload the game or reuse its assets.
