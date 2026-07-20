---
document type: cmdlet
external help file: POSH-UserPukMGT-Help.xml
HelpUri: ''
Locale: en-US
Module Name: POSH-UserPukMGT
ms.date: 07/08/2026
PlatyPS schema version: 2024-05-01
title: Get-PWSHPUKMGT-DeviceSerial
---

# Get-PWSHPUKMGT-DeviceSerial

## SYNOPSIS

Gets the crypto device serial number linked to a user.

## SYNTAX

### __AllParameterSets

```
Get-PWSHPUKMGT-DeviceSerial [-Identity] <string> [-Server <string>] [<CommonParameters>]
```

## DESCRIPTION

Resolves the given identity in Active Directory, looks up its PWSHPUKMGT record in the
configured hosting backend (flat file or Active Directory), and returns the linked crypto
device serial number.
The stored PUK is never included in the output.

## EXAMPLES

### EXAMPLE 1

Get-PWSHPUKMGT-DeviceSerial -Identity 'alice'

### EXAMPLE 2

Get-ADUser -Filter * | Get-PWSHPUKMGT-DeviceSerial

## PARAMETERS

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

Has `Identity`, `DistinguishedName`, and `SerialNumber` properties.

## NOTES

## RELATED LINKS

None.
