---
applyTo: "**/*.ps1,**/*.psm1,**/*.psd1"
---

# PowerShell Style Guide

Follow these conventions for PowerShell scripts, modules, and tests. Match existing files in the current repository when they already follow this guide.

## Formatting and Syntax

- Indent with tabs throughout function bodies, scripts, and tests.
- Use K&R / OTBS braces: opening brace on the same line (`Function X {`, `if (...) {`, `} else {`).
- Write `Function`, `Begin`, `Process`, and `End` in PascalCase.
- Use full PascalCase cmdlet names. Do not use aliases such as `%`, `?`, or `select`.
- Prefer double quotes. Use single quotes for simple literal tokens or tags.
- Use PascalCase for parameters and hashtable keys. Use camelCase for local variables.
- Splat command parameters with camelCase hashtables whose names end in `Params` (`$queryParams`, `$funcParams`) and invoke them as `@queryParams` / `@funcParams`.
- Use inline `#` comments to explain intent. Use `<# ... #>` blocks to explain algorithms. Use `#region` / `#endregion` for long sections.

## Naming and Function Layering

- Public functions use approved `Verb-Noun` names. They validate prerequisites, orchestrate workflows, and emit clean output.
- Private helper functions use PascalCase with no hyphen (for example `GetModuleData`, `NormalizeSchedule`) so they cannot clash with exported commands. They own data retrieval and transformation.
- Put one function in each `.ps1` file. The filename matches the function name.

## Function Anatomy

Write functions in this order:

1. `Function Name {`
2. Comment-based help (`<# ... #>`) inside the function body for public functions.
3. `[CmdletBinding()]`, followed by `[OutputType(...)]` when the output type is known.
4. `param ( ... )` with a blank line between parameters. Put each attribute on its own line. Use `[Parameter(Mandatory)]` without `=$true`. Give parameters explicit types. Use `[bool] $Option = $true` for boolean options.
5. `Begin { }`, `Process { }`, and `End { }` blocks.
6. Emit `[PSCustomObject]@{...}` with PascalCase properties. Use `Write-Output -InputObject $result -NoEnumerate` when returning a collection intact.

Example:

```powershell
Function Get-ExampleItem {
	<#
	.SYNOPSIS
		Returns example items for the supplied name.
	#>
	[CmdletBinding()]
	[OutputType([PSCustomObject])]
	param (
		[Parameter(Mandatory)]
		[string] $Name,

		[bool] $IncludeDetails = $true
	)

	Begin {
		Write-Verbose "Starting $($MyInvocation.MyCommand)"
	}

	Process {
		$result = [PSCustomObject]@{
			Name           = $Name
			IncludeDetails = $IncludeDetails
		}

		Write-Output -InputObject $result
	}

	End {
		Write-Verbose "Ending $($MyInvocation.MyCommand)"
	}
}
```

## Error Handling and Logging

- Use `throw` for prerequisite checks and invalid input.
- Pass `-ErrorAction Stop` on external calls, or `ErrorAction = "Stop"` in splats.
- Use `try` / `catch` with `Write-Warning` and `continue` for recoverable item-level failures.
- Log lifecycle boundaries in `Begin` and `End` with `Write-Verbose "Starting $($MyInvocation.MyCommand)"` and `Write-Verbose "Ending $($MyInvocation.MyCommand)"`.
- Use `Write-Debug` for queries and intermediate inspection.
- A local `WV` verbose helper inside `Begin` is optional when verbose logging is heavy.

## Module Architecture and Builds

- Module layout:
  - `Default.Build.ps1`
  - `Build/` (`Build.Tasks.ps1`, `Test.Tasks.ps1`, `Publish.Tasks.ps1`)
  - `Test/`
  - `<ModuleName>/` containing `.psd1`, `.psm1`, `Public/`, `Private/`, and optional `Classes/`
- The development `.psm1` dot-sources `*.ps1` across subfolders, skipping `*.Tests.ps1` and `Classes`.
- `InvokeBuild` compiles `Private` then `Public` into one `.psm1` with `# source: <file>` markers and sets `FunctionsToExport` in the `.psd1` from `Public/` filenames.

## Testing and Script Analysis

- Use Pester 5 (`BeforeDiscovery`, `BeforeAll`, `-ForEach`, `New-PesterConfiguration`).
- Use `Describe` / `Context` / `It` with behavior-phrased names and `#Arrange` / `#Act` / `#Assert` sections.
- Tag pre-build tests `"Test"` and compiled post-build tests `"Build"`.
- Dot-source private files directly to unit-test them.
- Run `Invoke-ScriptAnalyzer` per source file inside Pester and require zero findings.
