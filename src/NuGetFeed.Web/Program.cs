// The feed is made of files only: this application serves the folder of the share, read only.
// The files are written by Publish-Feed.ps1, from the PC, on the same share.
using Microsoft.AspNetCore.StaticFiles;
using Microsoft.Extensions.FileProviders;

var builder = WebApplication.CreateBuilder(args);

// Where App Service mounts the Azure Files share; set FeedRoot to run elsewhere.
var root = builder.Configuration["FeedRoot"] is { Length: > 0 } configured ? configured : @"C:\mounts\nuget";

var app = builder.Build();

var types = new FileExtensionContentTypeProvider();
types.Mappings[".nupkg"] = "application/octet-stream";
types.Mappings[".nuspec"] = "application/xml";

var options = new StaticFileOptions { FileProvider = new PhysicalFileProvider(root), ContentTypeProvider = types };
app.UseDefaultFiles(new DefaultFilesOptions { FileProvider = options.FileProvider });
app.UseStaticFiles(options);

app.Run();
