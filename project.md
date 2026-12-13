# meta-meta-coil

Coil metaprograms declare what they read, produce and own. A project selects the
implementations and connects them. This repository supplies the `interop` Coil
package. Both Live Coil and Safe Coil depend on it. The package itself depends
only on Coil.

Start with the [overview](README.md), [contract reference](docs/contracts.md)
or [live platform walkthrough](examples/live-safe/README.md). Run `./test.sh`
for the standalone suite and `./test.sh --integration` with both sibling
checkouts present. [Project notes](pad://meta-meta-coil).
