# Microsoft.Maui.Testing: the README's "Switch to NUnit" steps end in a crash

A `mauitest` project changed as [Switch to NUnit](https://github.com/dotnet/maui-labs/blob/ce18150fc248e0239d2ee69d23c368434549246f/src/Testing/README.md#L82-L111) says reports no test.
On Mac Catalyst the app ends with `PlatformNotSupportedException` from `Console.CancelKeyPress`, and on iOS no test result arrives.

Issue: https://github.com/dotnet/maui-labs/issues/1134

## Run it

With .NET SDK 11.0.100, workload set 11.0.101.1 (`dotnet workload install maui-ios maui-maccatalyst`), Xcode 27.2 and a booted iOS simulator:

```bash
patch -p1 < readme.patch
dotnet test -f net11.0-maccatalyst
```

**Expected:** one test passes.

**Actual:** exit code 134, `System.PlatformNotSupportedException` at `System.Console.add_CancelKeyPress`.

## What is here

- `dotnet new mauitest` from Microsoft.Maui.Testing.Templates 0.1.0-preview.19.26623.4, trimmed to iOS and Mac Catalyst, with MSTest.
  .NET MAUI is pinned to 11.0.20, because the template's default version doesn't restore.
- `readme.patch`: the README's NUnit steps, with its versions.
- `fix.patch`: the same steps with versions that work.
- `repro.sh`: the four jobs of [the workflow](.github/workflows/repro.yml).
  - `bug` applies `readme.patch` and passes while no test is reported.
  - `nunit-4.4.0` uses the README's NUnit version with the working adapter: Mac Catalyst passes, and iOS still reports nothing.
  - `control` runs the template as it comes, with MSTest.
  - `fix` applies `fix.patch` and runs the NUnit test on both platforms.

## Versions that work on iOS and Mac Catalyst

```xml
<PackageReference Include="Microsoft.Maui.Testing" Version="0.1.0-preview.19.26623.4" />
<PackageReference Include="NUnit" Version="5.1.0" />
<PackageReference Include="NUnit3TestAdapter" Version="5.2.0" />
<PackageReference Include="Microsoft.Testing.Extensions.VSTestBridge" Version="2.3.2" />
```

They don't work on Android: in a separate trial no test ran (`CodeBase is not supported on assemblies loaded from a single-file bundle`).

The adapter's crash is [nunit/nunit3-vs-adapter#1549](https://github.com/nunit/nunit3-vs-adapter/issues/1549).
