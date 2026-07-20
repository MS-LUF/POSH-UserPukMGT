---
document type: cmdlet
external help file: POSH-UserPukMGT-Help.xml
HelpUri: ''
Locale: en-US
Module Name: POSH-UserPukMGT
ms.date: 07/08/2026
PlatyPS schema version: 2024-05-01
title: Get-PWSHPUKMGT-Puk
---

# Get-PWSHPUKMGT-Puk

## SYNOPSIS

Gets the PUK and linked crypto device serial number for a user.

## SYNTAX

### __AllParameterSets

```
Get-PWSHPUKMGT-Puk [-Identity] <string> [-AsPlainText] [-Server <string>] [<CommonParameters>]
```

## DESCRIPTION

Resolves the given identity in Active Directory, looks up its PWSHPUKMGT record in the
configured hosting backend (flat file or Active Directory), and returns the stored PUK
alongside the linked crypto device serial number.
The PUK is returned as a SecureString
by default; pass -AsPlainText to receive it as a plain string instead.
Because -AsPlainText
puts the PUK in clear text in the pipeline (and in any transcript or log that captures pipeline
output), it should only be used when that risk is understood and accepted by the caller.

## EXAMPLES

### EXAMPLE 1

Get-PWSHPUKMGT-Puk -Identity 'alice'

### EXAMPLE 2

Get-PWSHPUKMGT-Puk -Identity 'alice' -AsPlainText

## PARAMETERS

### -AsPlainText

Return the PUK as a plain string instead of a SecureString.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Identity

A SamAccountName, UserPrincipalName, or DistinguishedName identifying the user.
Accepts
pipeline input, including AD user objects.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases:
- SamAccountName
- UserPrincipalName
- DistinguishedName
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: true
  ValueFromPipeline: true
  ValueFromPipelineByPropertyName: true
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Server

The domain controller to run the underlying LDAP requests against.
Defaults to the value
configured in hosting.activeDirectory.server, or, if that is not set either, to the primary
domain controller (PDC emulator) of the current domain.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

### System.String

## OUTPUTS

### PSCustomObject

Has `Identity`, `DistinguishedName`, `SerialNumber`, and `Puk` properties. `Puk` is a
`SecureString` unless `-AsPlainText` is specified.

## NOTES

## RELATED LINKS

None.
