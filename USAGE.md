# Usage

## Installation

Follow [docs/AZURE.md](docs/AZURE.md): resources, mount, deployment, custom domain, mapped share and `feed.json`.

## Publish packages

```powershell
./Publish-Feed.ps1 -Package 'Fabric.Rest@0.1.0-net11-preview.2'          # plan
./Publish-Feed.ps1 -Package 'Fabric.Rest@0.1.0-net11-preview.2' -Apply   # do it
```

Only the named packages are copied, from the source folder of `feed.json` (or `-Source`). Publishing is public. A published version cannot be
replaced with another content: give the package a new version. Name the dependencies too.

## Use the feed

In the `nuget.config` of a solution:

```xml
<add key="myfeed" value="https://nuget.example.com/v3/index.json" />
```

## Try it on the PC

```powershell
./Publish-Feed.ps1 -Target C:\temp\feed -BaseUrl http://localhost:5199 -Package <Id@Version> -Apply
dotnet run --project src/NuGetFeed.Web -- --FeedRoot C:\temp\feed --urls http://localhost:5199
```

NuGet keeps the service index for 30 minutes: after a change to it, `dotnet nuget locals http-cache --clear`.

For a restore from `http://localhost`, the source needs `allowInsecureConnections="true"`.
