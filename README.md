# integer

Use this package when you need a signed whole number that must stay exact at any size, such as a large intermediate product, a literal wider than Int128, or the greatest common divisor or least common multiple of two machine integers whose result may not fit their type.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €2,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/integer", branch: "main")`
- `.product(name: "Integer", package: "integer")`

## Products

- `Integer` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Integer

- `Integer` (struct)
- `Integer.Error` (enum)
- `Integer.Natural` (struct)
- `Integer.Primality` (enum)
- `Integer.Sum` (struct)
