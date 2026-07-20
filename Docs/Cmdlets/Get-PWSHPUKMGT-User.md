---
document type: cmdlet
external help file: POSH-UserPukMGT-Help.xml
HelpUri: ''
Locale: en-US
Module Name: POSH-UserPukMGT
ms.date: 07/08/2026
PlatyPS schema version: 2024-05-01
title: Get-PWSHPUKMGT-User
---

# Get-PWSHPUKMGT-User

## SYNOPSIS

Gets the user linked to a crypto device serial number.

## SYNTAX

### __AllParameterSets

```
Get-PWSHPUKMGT-User [-SerialNumber] <string> [-Server <string>] [<CommonParameters>]
```

## DESCRIPTION

Looks up the PWSHPUKMGT record for the given crypto device serial number in the configured
hosting backend (flat file or Active Directory) and returns the linked user's identity.
In both hosting models the serial number is stored inside an encrypted blob, so this search
is performed by decrypting and comparing candidate records; it is not an indexed lookup.

## EXAMPLES

### EXAMPLE 1

Get-PWSHPUKMGT-User -SerialNumber 'YK-00123456'

## PARAMETERS

### -SerialNumber

The crypto device serial number to search for.
Accepts pipeline input.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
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

Has `SerialNumber` and `DistinguishedName` properties.

## NOTES

## RELATED LINKS

None.
