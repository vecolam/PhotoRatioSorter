# Photo Ratio Sorter - Texts: loads app\lang\*.json and provides Get-LocText
# Loaded by PhotoRatioSorter.ps1 (dot-sourced, shares its variables). Do not run on its own.

# ==============================================================================
# Localization: all texts live in app\lang\*.json (en.json is the fallback)
# ==============================================================================
$script:AvailableLanguages = [ordered]@{}
$script:LocStrings = @{}
$script:LocHelp    = @()
$script:ActiveLangCode = "en"
$script:LanguageSetting = "Auto"

function Initialize-Localization([string]$RequestedLang = "Auto") {
    $script:AvailableLanguages.Clear()

    if (Test-Path -LiteralPath $LangDir -PathType Container) {
        $langFiles = Get-ChildItem -LiteralPath $LangDir -Filter "*.json" -File -ErrorAction SilentlyContinue | Sort-Object Name
        foreach ($lf in $langFiles) {
            try {
                $parsed = (Get-Content -LiteralPath $lf.FullName -Raw -Encoding UTF8) | ConvertFrom-Json
                if ($null -eq $parsed) { continue }
                $code = if ($null -ne $parsed.Meta -and -not [string]::IsNullOrWhiteSpace([string]$parsed.Meta.Code)) {
                    ([string]$parsed.Meta.Code).Trim().ToLowerInvariant()
                } else {
                    [System.IO.Path]::GetFileNameWithoutExtension($lf.Name).ToLowerInvariant()
                }
                $name = if ($null -ne $parsed.Meta -and -not [string]::IsNullOrWhiteSpace([string]$parsed.Meta.Name)) {
                    [string]$parsed.Meta.Name
                } else { $code }
                $cultures = @()
                if ($null -ne $parsed.Meta -and $null -ne $parsed.Meta.MatchCultures) {
                    $cultures = @($parsed.Meta.MatchCultures | ForEach-Object { ([string]$_).Trim().ToLowerInvariant() } | Where-Object { $_ -ne "" })
                }
                if ($cultures.Count -eq 0) { $cultures = @($code) }

                $strMap = @{}
                if ($null -ne $parsed.Strings) {
                    foreach ($prop in $parsed.Strings.PSObject.Properties) {
                        $strMap[$prop.Name] = [string]$prop.Value
                    }
                }
                $helpArr = @()
                if ($null -ne $parsed.HelpSections -and $parsed.HelpSections.Count -gt 0) {
                    foreach ($hs in $parsed.HelpSections) {
                        $helpArr += @{ Title=[string]$hs.Title; Bullets=@($hs.Bullets | ForEach-Object { [string]$_ }) }
                    }
                }

                $script:AvailableLanguages[$code] = [PSCustomObject]@{
                    Code=$code; Name=$name; MatchCultures=$cultures; Strings=$strMap; HelpSections=$helpArr
                }
            } catch {}
        }
    }

    $chosenCode = "en"
    $req = if ([string]::IsNullOrWhiteSpace($RequestedLang)) { "Auto" } else { $RequestedLang.Trim() }
    if ($req.Equals("Auto", [System.StringComparison]::OrdinalIgnoreCase)) {
        $sysTwoLetter = [System.Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName.ToLowerInvariant()
        $matched = $null
        foreach ($entry in $script:AvailableLanguages.Values) {
            if ($entry.MatchCultures -contains $sysTwoLetter -or $entry.Code -eq $sysTwoLetter) {
                $matched = $entry.Code; break
            }
        }
        $chosenCode = if ($null -ne $matched) { $matched } else { "en" }
    } else {
        $reqLow = $req.ToLowerInvariant()
        if ($script:AvailableLanguages.Contains($reqLow)) { $chosenCode = $reqLow }
    }

    if (-not $script:AvailableLanguages.Contains($chosenCode) -and $script:AvailableLanguages.Count -gt 0) {
        $chosenCode = @($script:AvailableLanguages.Keys)[0]
    }

    # English is the base layer, so a key missing in another language still shows English text
    $script:ActiveLangCode = $chosenCode
    $script:LocStrings = @{}
    $enObj = $script:AvailableLanguages["en"]
    if ($null -ne $enObj) {
        foreach ($k in $enObj.Strings.Keys) { $script:LocStrings[$k] = $enObj.Strings[$k] }
    }
    $langObj = $script:AvailableLanguages[$chosenCode]
    if ($null -ne $langObj -and $null -ne $langObj.Strings) {
        foreach ($k in $langObj.Strings.Keys) { $script:LocStrings[$k] = $langObj.Strings[$k] }
    }

    if ($null -ne $langObj -and $null -ne $langObj.HelpSections -and $langObj.HelpSections.Count -gt 0) {
        $script:LocHelp = $langObj.HelpSections
    } elseif ($null -ne $enObj) {
        $script:LocHelp = $enObj.HelpSections
    } else {
        $script:LocHelp = @()
    }
}

function Get-LocText {
    param([string]$Key, [Parameter(ValueFromRemainingArguments=$true)][object[]]$FmtArgs)
    $val = $null
    if ($null -ne $script:LocStrings -and $script:LocStrings.ContainsKey($Key)) {
        $val = [string]$script:LocStrings[$Key]
    } else {
        $val = $Key
    }
    if ($null -ne $FmtArgs -and $FmtArgs.Count -gt 0) {
        if ($FmtArgs.Count -eq 1 -and $FmtArgs[0] -is [System.Array]) { $FmtArgs = $FmtArgs[0] }
        try { return [string]::Format($val, $FmtArgs) } catch { return $val }
    }
    return $val
}

# Pre-load saved language preference before creating any dialogs or GUI controls
if (Test-Path -LiteralPath $ConfigPath) {
    try {
        $preCfg = (Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8) | ConvertFrom-Json
        if ($null -ne $preCfg -and -not [string]::IsNullOrWhiteSpace([string]$preCfg.Language)) {
            $script:LanguageSetting = [string]$preCfg.Language
        }
    } catch {}
}
Initialize-Localization $script:LanguageSetting
