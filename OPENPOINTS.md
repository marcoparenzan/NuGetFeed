# Open points

- `az webapp deploy` (CLI 2.94.1, Microsoft Entra token with MFA, SCM basic authentication disabled) got `403` with an empty body from
  `POST /api/publish` on 2026-12-13. The application was deployed by hand instead. Cause not known.
- Verified on the public address (2026-12-13): AzureIoTShipyard restored the 8 packages with an empty cache, built and passed its
  library tests; `dotnet package search` and `dotnet add package` work.
- Not verified: browsing from Visual Studio.
- A search returns every package, whatever the text.
- [docs/AZURE.md](docs/AZURE.md) was not run from start to end: the resources of the first instance were created before the guide was written.
- The packages have no symbols, README or licence file beyond what their `.nupkg` holds.
- The script has no way to unlist or remove a version.
