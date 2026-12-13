# NuGetFeed

A public, read-only NuGet v3 feed made of static files: <https://nuget.marcoparenzan.com/v3/index.json>.

- `Publish-Feed.ps1` copies packages from the PC to an Azure Files share and writes the index files.
- `src/NuGetFeed.Web` serves the folder where App Service mounts that share. It has no other logic.

**State (2026-12-13):** online, with 8 packages of DotNetAzureHarness and FabricShipyard. See [OPENPOINTS](OPENPOINTS.md).

Documentation: [USAGE](USAGE.md) · [ARCHITECTURE](ARCHITECTURE.md) · [ROADMAP](ROADMAP.md) · [OPENPOINTS](OPENPOINTS.md)

MIT, Copyright (c) 2026 Marco Parenzan.
