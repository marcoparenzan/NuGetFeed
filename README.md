# NuGetFeed

Your own public NuGet v3 feed on Azure, made of static files: an App Service serves an Azure Files share, and a script on your PC
writes the packages and the indexes on that share. No database, no push endpoint, no API key.

- `Publish-Feed.ps1` copies packages to the share and writes the index files.
- `src/NuGetFeed.Web` serves the folder where App Service mounts the share. It has no other logic.

**Set up your own: [docs/AZURE.md](docs/AZURE.md).**

It serves restore, `dotnet add package` and `dotnet package search`. A search returns every package, and a version cannot be
removed with the script: it is meant for a small set of one author's packages. Everything on it is public.

The author's instance is <https://nuget.marcoparenzan.com/v3/index.json>.

Documentation: [USAGE](USAGE.md) · [ARCHITECTURE](ARCHITECTURE.md) · [ROADMAP](ROADMAP.md) · [OPENPOINTS](OPENPOINTS.md)

MIT, Copyright (c) 2026 Marco Parenzan.
