# Set up your own feed in Azure

What you get: `https://<your address>/v3/index.json`, readable by anyone, written only by who holds the key of a file share.

**Everything you put on this feed is public.** The application has no authentication: do not publish packages that must stay private.

The commands are PowerShell 7 with the Azure CLI. They describe the feed of this repository's author, but have not been run from this
page from start to end: read each result before the next step. Azure resources are billed.

## What you need

- An Azure subscription where you can create resources.
- Azure CLI (`az login`), .NET 11 SDK, PowerShell 7.
- A Windows PC that can reach Azure Files (SMB, TCP port 445; many home and office networks block it).

## 1. Names

```powershell
$group   = 'my-feed'                 # resource group
$region  = 'westeurope'
$plan    = 'my-feed-plan'            # App Service plan
$app     = 'my-nuget-feed'           # web app: unique in Azure
$account = 'mynugetfeed123'          # storage account: unique, 3 to 24 lowercase letters and digits
```

## 2. Resources

```powershell
az group create -n $group -l $region

# Windows plan. The author uses S1; a custom domain with a managed certificate needs at least Basic (B1).
az appservice plan create -g $group -n $plan -l $region --sku B1

az webapp create -g $group -p $plan -n $app --runtime 'dotnet:11'
az webapp update -g $group -n $app --https-only true
az webapp config set -g $group -n $app --always-on true

az storage account create -g $group -n $account -l $region --sku Standard_LRS --kind StorageV2
az storage share-rm create -g $group --storage-account $account -n nuget
```

## 3. Mount the share in the web app

```powershell
$key = az storage account keys list -g $group -n $account --query '[0].value' -o tsv
az webapp config storage-account add -g $group -n $app --custom-id nuget --storage-type AzureFiles `
    --account-name $account --share-name nuget --access-key $key --mount-path '\mounts\nuget'
az webapp config storage-account list -g $group -n $app --query '[].{name:name, state:value.state}' -o table   # state: Ok
```

The application reads `C:\mounts\nuget`. With another mount path, set the app setting `FeedRoot`. The last command prints no key;
without `--query` it does.

## 4. Deploy the application

```powershell
dotnet publish src/NuGetFeed.Web -c Release -o publish
Compress-Archive publish\* NuGetFeed.zip -Force
az webapp deploy -g $group -n $app --src-path NuGetFeed.zip --type zip
```

If `az webapp deploy` answers `403`, deploy by hand: open `https://<scm host>/ZipDeployUI` and drag **the zip file** from Explorer
onto the file list. The scm host is in `az webapp show -g $group -n $app --query enabledHostNames`.

The page of the app answers 404 until the first publication: there is no file to serve yet.

## 5. Custom domain (optional)

At your DNS provider create a `CNAME` for the name you want to the host `az webapp show -g $group -n $app --query defaultHostName`,
and the `TXT` record `asuid.<name>` with the value of `--query customDomainVerificationId`. Then:

```powershell
$domain = 'nuget.example.com'
az webapp config hostname add -g $group --webapp-name $app --hostname $domain
$thumb = az webapp config ssl create -g $group -n $app --hostname $domain --query thumbprint -o tsv   # free managed certificate
az webapp config ssl bind -g $group -n $app --certificate-thumbprint $thumb --ssl-type SNI
```

The certificate can take some minutes; if `thumbprint` is empty, read it later from `az webapp config ssl list -g $group`.

## 6. Map the share on the PC

```powershell
$key = az storage account keys list -g $group -n $account --query '[0].value' -o tsv
net use N: "\\$account.file.core.windows.net\nuget" $key /user:localhost\$account /persistent:yes
```

This key writes on the feed and reads the whole storage account: keep it as a password.

## 7. Publish

Copy `feed.sample.json` to `feed.json` (not tracked by git) and set your values:

```json
{ "source": "C:\\packages", "target": "N:\\", "baseUrl": "https://nuget.example.com" }
```

```powershell
./Publish-Feed.ps1 -Package 'My.Library@1.0.0'          # plan: nothing is written
./Publish-Feed.ps1 -Package 'My.Library@1.0.0' -Apply   # publish
```

Name the dependencies of your package too, unless they are on nuget.org. Check:

```powershell
dotnet package search My --source https://nuget.example.com/v3/index.json
```

## 8. Use it

`nuget.config` next to a solution:

```xml
<?xml version="1.0" encoding="utf-8"?>
<configuration>
  <packageSources>
    <add key="nuget.org" value="https://api.nuget.org/v3/index.json" protocolVersion="3" />
    <add key="myfeed" value="https://nuget.example.com/v3/index.json" protocolVersion="3" />
  </packageSources>
</configuration>
```

Your package names are not reserved on nuget.org: someone could publish the same name there. Use
[package source mapping](https://learn.microsoft.com/nuget/consume-packages/package-source-mapping) to take your names only from your
feed, or ask nuget.org for a [reserved prefix](https://learn.microsoft.com/nuget/nuget-org/id-prefix-reservation).

## Remove it

`az group delete -n $group` deletes everything, packages included. On the PC: `net use N: /delete`.
