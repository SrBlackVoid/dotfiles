---
applyTo: "**/*.ps1,**/*.psm1,**/*.psd1"
---

# PowerShell Style Guide

Follow these conventions for PowerShell scripts, modules, and tests.
Match existing files in the current repository when they already follow this guide.

## Scope

- Check the `Author` field in the module manifest (`.psd1`) when working on an existing module.
  If the module is authored by someone else, defer to that project's established conventions
  whenever they conflict with these personal preferences.
	- That includes conventions such as no-hyphen private helper names.

## Runtime Target

- Primarily develop for PowerShell 7.
	- Err on the side of Windows PowerShell 5.1 compatibility as much as possible.
	- Follow a project's manifest or template when it specifies otherwise.

## Formatting and Syntax

- Indent with tabs throughout function bodies, scripts, and tests.
- Treat 80-100 columns as a soft warning limit.
	- Break long pipelines after `|` onto an indented next line.
	- Defined string literals may exceed 80-100 columns unless excessive.
- No line-continuation backticks: almost never wrap a command across lines with trailing backticks; they break silently on a stray trailing space and hurt readability.
	- When an argument list gets long, splat it instead.
	- Otherwise rely on natural continuation after `|`, operators, commas, and open brackets.
- Use K&R / OTBS braces.
	- Opening brace on the same line (`Function X {`, `if (...) {`, `} else {`).
- Write `Function`, `Begin`, `Process`, and `End` in PascalCase.
- Use full PascalCase cmdlet names in raw source code to satisfy PSScriptAnalyzer.
	- Defining `[Alias()]` on functions and parameters
	  for interactive ease of use is fine.
- Prefer double quotes. Use single quotes for simple literal tokens or tags.
- Use PascalCase for parameters and hashtable keys. Use camelCase for local variables.
- Splat with camelCase `*Params` hashtables (`@queryParams`).
	- Use splatting to avoid exceeding ~80-90 columns (typically 3+ parameters).
	- Also splat when reusing common parameter-value pairs across multiple calls in a function.
	- Adjust the hashtable or override parameters inline for exception cases.
- Prefer self-explanatory code and `Write-Verbose` step markers over inline comments.
	- Reserve comments for exceptions or genuinely weird or non-obvious cases.
	- Use `#region` / `#endregion` to mark cohesive process stages.
	- Regions also serve as editor folds.
- Use blank lines to group related statements into logical paragraphs.
	- This gives lightweight visual structure without overusing `#region` or `Begin` / `Process` / `End`.
	- Separate input-derived initialization from standalone state
	  or return-value declarations so key variables stand out.
	- Separate setup lines from the processing blocks (`while`, `foreach`, `if`, etc.) that consume them.

## Conciseness

- Favor consolidation over unnecessary repetition or fragmented process breakdowns.
	- Keep this pragmatic rather than strict DRY.
	- Custom objects, PowerShell `class`, and `enum` definitions are encouraged
      when they make data modeling, processing, or validation easier to grasp.
- Start with the happy path, including basic validation and error checking.
	- Layer resilience around it afterward.
	- Avoid messy premature error-proofing.

## Performance

- Prefer .NET / C# types and direct methods over slower cmdlets
  and heavy pipeline usage when clear and feasible. Some examples:
	- Use `[System.Collections.Generic.List[T]]` over arrays.
	- Use `HashSet`, `Queue`, `Stack`, and similar types where appropriate.
	- Pipelines and `Where-Object` are still fine.
	- Prefer a clear `foreach` loop with an `if` check when it is easy to read and faster.
- Calibrate optimization to expected data volume rather than sacrificing readability prematurely.
	- For small workloads (roughly up to ~100 items), idiomatic cmdlets
	  like `Group-Object`, `Compare-Object`, and arrays are fine.
	- For thousands of records or more, lean into .NET collections, LINQ, and direct methods.
- Hybrid C#/PowerShell modules are welcome when they bring meaningful performance gains.
	- `.cs` class files can handle heavy data formatting and processing (alongside `.sln`, `.csproj`, and xUnit tests).
- Do a trim/cleanup pass once logic works.
	- Remove unused variables, redundant steps, or multi-step logic that can be simplified.

## Naming and Function Layering

- Public functions use approved `Verb-Noun` names.
	- Public function files are strictly one function per `.ps1` file.
- Private helper functions use PascalCase with no hyphen (for example `GetModuleData`, `NormalizeSchedule`).
	- They cannot clash with exported commands.
	- If the `.psd1` `Author` is someone else, follow that module's existing private-helper naming instead.
- Follow the one-function-per-`.ps1` rule in about 95% of cases.
	- Public function files are strictly one function.
	- Private or script files may include a small helper function or class
	  that is strictly unique to that file's main function.
- Separate data retrieval, pure data processing or transformation, and state-changing actions.
	- Business logic can then be unit-tested cleanly without mocks.

## Function Anatomy

Write functions in this order:

1. `Function Name {`
2. Comment-based help (`<# ... #>`) inside the function body
   for both public and private functions.
3. `[CmdletBinding()]`, followed by `[OutputType(...)]` when the output type is known.
	- Support `SupportsShouldProcess` on state-changing commands.
		- This aligns with PSScriptAnalyzer so operations can be shadow-run and confirmed safely with `-WhatIf` / `-Confirm` before mutating state.
		- Scope `$PSCmdlet.ShouldProcess()` blocks narrowly, like `try` / `catch`—wrap only what actually needs to be gated (typically the state-changing call, plus any dependent follow-up or `else` fallback).
		- Keep general control flow, data processing, and `Write-*` output outside the block so `-WhatIf` shadow runs still execute normally and emit full output.
4. `param ( ... )` with a blank line between parameters.
	- Put each attribute on its own line.
	- Use `[Parameter(Mandatory)]` without `=$true`.
	- Add `[Alias()]` where helpful for interactive use.
5. Strive for explicit parameter types when feasible.
	- This is not a hard requirement when external SDK or API types get unwieldy,
	  such as Microsoft Graph or Active Directory objects.
6. Prefer `[switch]` over `[bool]` for boolean flags when feasible.
	- There is no hard requirement to assign a default value on `[bool]`.
7. `Begin` / `Process` / `End` blocks are optional.
	- Use them when technically required (pipeline input, guaranteed cleanup).
	- Also use them as an organizational aid on larger functions.
	- Skip them, or use `#region` stages, on simple functions.
8. Emit `[PSCustomObject]@{...}` with PascalCase properties.
	- Use `Write-Output -InputObject $result -NoEnumerate`
	  when preserving a collection type intact matters.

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
		[Alias("Name")]
		[string] $ItemName,

		[switch] $IncludeDetails
	)

	Write-Verbose "Starting $($MyInvocation.MyCommand)"

	#region Retrieve
	Write-Verbose "Retrieving example item data"
	$queryParams = @{
		Name        = $ItemName
		ErrorAction = "Stop"
	}
	$itemData = Get-ExampleData @queryParams
	#endregion Retrieve

	#region Transform
	Write-Verbose "Building example item output"
	$result = [PSCustomObject]@{
		Name           = $itemData.Name
		IncludeDetails = [bool] $IncludeDetails
	}
	#endregion Transform

	Write-Output -InputObject $result
	Write-Verbose "Ending $($MyInvocation.MyCommand)"
}
```

## Error Handling and Logging

- Use `throw` for prerequisite checks and invalid input.
- Functions that interact with external services should validate
  that the required connection or context is already present.
	- Perform this as an early check and `throw` if missing.
	- Do not establish or auto-connect service sessions inside the function.
	- Connecting is a separate responsibility.
- Use `[securestring]` or `[pscredential]` where appropriate. Never hardcode secrets.
	- Keep secrets, tokens, and sensitive values out of `Write-Verbose` and `Write-Debug` output.
- Choose error handling per call site rather than forcing one pattern:
	- `-ErrorAction Stop` to hard-trip a `try` / `catch`.
	- `-ErrorAction SilentlyContinue` (or the default), followed by checking the result variable.
	- Typed `catch` blocks (for example distinct HTTP status codes).
	- `-ErrorVariable`.
	- `try` / `catch` with `Write-Warning` and `continue` for recoverable item-level failures.
- Prefer `Write-Verbose` for brief step declarations and debugging guideposts.
	- `"Starting $($MyInvocation.MyCommand)"` /
	  `"Ending $($MyInvocation.MyCommand)"` lifecycle lines
	  are good practice for main functions.
	- They are not required inside `Begin` / `End`.
	- They are fine to skip in small helpers.
	- A local `WV` verbose helper remains optional.
- Use `Write-Debug` to inspect parameters fed into state-changing cmdlets (`New-*`, `Set-*`, `Remove-*`).
	- Also use `Write-Debug` to troubleshoot tricky algorithms or potential trouble spots.

## Module Architecture and Builds

- `InvokeBuild` is the build tool of choice.
	- `Default.Build.ps1` orchestrates tasks in `Build/` across three adaptable stages.
	- `Test` is for pre-checks.
	- `Build` compiles module components and optional post-build artifact tests.
	- `Publish` pushes to repositories and handles local install.
- Project outlines generally follow project Plaster templates.
- Declare dependencies via `#Requires -Modules`
  and module manifest `RequiredModules`.
	- Do not call `Import-Module` inside functions.
- Root layout includes:
	- `Default.Build.ps1`
	- `Build/`
	- `Test/`
	- `<ModuleName>/` (`Public/`, `Private/`, optional `Classes/`, `.psd1`, `.psm1`)
	- Gitignored `Logs/` and `Output/` folders
	- A planned gitignored `Release/` folder at the root for build compilations
- The development `.psm1` dot-sources `*.ps1` across subfolders,
  skipping `*.Tests.ps1` and `Classes`.
	- `CompileModule` merges `Private` then `Public` into one `.psm1` with `# source: <file>` markers.
	- It sets `FunctionsToExport` in the `.psd1` from `Public/` filenames.

## Testing and Script Analysis

- Use Pester 5 (`BeforeDiscovery`, `BeforeAll`, `-ForEach`, `New-PesterConfiguration`).
- Use `Describe` / `Context` / `It` with behavior-phrased names
  and `#Arrange` / `#Act` / `#Assert` sections.
- Tag pre-build tests `"Test"` and compiled post-build tests `"Build"`.
- Dot-source private files directly to unit-test them.
- Organize tests across project levels under `Test/`.
	- A project-level module test file runs `Invoke-ScriptAnalyzer` across all internal files.
	- That project-level file can be invoked via `Invoke-Build Test`.
	- Per-function test files can also be checked individually.
	- Require zero findings.
- Avoid mocks whenever possible.
	- Keep data retrieval separate from data processing so functions are tested on direct inputs and outputs.
	- For state-changing operations, prefer designing functions to output
	  the payload or intent fed into the state-changing command.
	- Tests can then validate results cleanly without mocking side effects.
