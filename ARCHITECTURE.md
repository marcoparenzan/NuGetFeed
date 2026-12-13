# Architecture

```
PC: Publish-Feed.ps1 ──► share "nuget" (mapped drive) ◄── mounted at \mounts\nuget ── App Service: NuGetFeed.Web ──► NuGet clients
```

Files on the share:

| Path | NuGet v3 resource |
|---|---|
| `v3/index.json` | service index |
| `v3/flatcontainer/{id}/index.json`, `{version}/{id}.{version}.nupkg`, `{id}.nuspec` | `PackageBaseAddress` |
| `v3/registration/{id}/index.json` | `RegistrationsBaseUrl` |
| `v3/search.json` | `SearchQueryService` (a static file ignores the query: every search returns every package) |

The indexes are rebuilt at each publication from the packages on the share. Writing is possible only through the share: there is no
push endpoint and no API key. The web application is read only and anonymous.
