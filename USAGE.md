# Usage

## Installation

1. PowerShell 7 and the .NET 11 SDK.
2. An Azure App Service (Windows) with an Azure Files share mounted at `\mounts\nuget`; the same share mapped on the PC (here `N:`).
3. Deploy the web application:

   ```powershell
   dotnet publish src/NuGetFeed.Web -c Release -o <folder>
   Compress-Archive <folder>\* NuGetFeed.zip
   az webapp deploy -g <group> -n <app> --src-path NuGetFeed.zip --type zip
   ```

   If the command answers `403`, drag `NuGetFeed.zip` (the file, from Explorer) onto `https://<app scm host>/ZipDeployUI`.

## Publish packages

```powershell
./Publish-Feed.ps1 -Package 'Fabric.Rest@0.1.0-net11-preview.2'          # plan
./Publish-Feed.ps1 -Package 'Fabric.Rest@0.1.0-net11-preview.2' -Apply   # do it
```

Only the named packages are copied, from `D:\Dev\NuGetLocalFeed` (`-Source`). Publishing is public. A published version cannot be
replaced with another content: give the package a new version. Name the dependencies too.

## Use the feed

In the `nuget.config` of a solution:

```xml
<add key="marcoparenzan" value="https://nuget.marcoparenzan.com/v3/index.json" />
```

## Try it on the PC

```powershell
./Publish-Feed.ps1 -Target C:\temp\feed -BaseUrl http://localhost:5199 -Package <Id@Version> -Apply
dotnet run --project src/NuGetFeed.Web -- --FeedRoot C:\temp\feed --urls http://localhost:5199
```

NuGet keeps the service index for 30 minutes: after a change to it, `dotnet nuget locals http-cache --clear`.

For a restore from `http://localhost`, the source needs `allowInsecureConnections="true"`.
