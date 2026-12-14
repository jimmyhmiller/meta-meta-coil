# Which Coil do I need?

Try `coil --version`. We tested [Safe Coil](https://github.com/jimmyhmiller/safe-coil), [Live Coil](https://github.com/jimmyhmiller/coil-live) and their [combined example](../examples/live-safe) with [Coil `49543df91b3e`](https://github.com/jimmyhmiller/coil/commit/49543df91b3ee7b1db1e3fa2531364ece64e1950). If you have that build or a recent build of Coil from source, go straight to the examples.

The GitHub release tagged `v0.1.0` and subsequent development builds both print `0.1.0`. Check the commit as well. The release, `d77d62e18d46`, predates compiler operations that these libraries use.

## Build a matching compiler

These commands use the bootstrap compiler that ships with the Coil sources. They install a private copy of Coil with its own standard library and JIT. You don't need to replace your usual compiler.

On Apple silicon, install the Xcode command line tools, Python 3, CMake and LLVM. If you use Homebrew, make sure `llvm-config` is on your path.

```sh
brew install cmake llvm
export PATH="$(brew --prefix llvm)/bin:$PATH"
```

From the directory where you keep your projects, run the following. On x86-64 Linux use `coil-seed-linux-x86_64` in place of `coil-seed` and install the C and LLVM development tools for your distribution.

```sh
git clone https://github.com/jimmyhmiller/coil.git coil-toolchain
cd coil-toolchain
git checkout --detach 49543df91b3ee7b1db1e3fa2531364ece64e1950

mkdir -p build/seed
cp bootstrap/seeds/native/coil-seed build/seed/coil
PATH="$PWD/build/seed:$PATH" python3 scripts/dev.py build candidate
python3 scripts/dev.py install --source build/bin/coil-candidate \
  --dest "$PWD/build/local/bin/coil" --no-warm-unit

export PATH="$PWD/build/local/bin:$PATH"
coil --version
cd ..
```

The first Live build compiles `coil.jit` and can take a few minutes. Later builds reuse it. When you open a new terminal, put the same `coil-toolchain/build/local/bin` directory on `PATH` there too.

## Try the libraries together

The three repositories use relative paths. Skip any clone you already have in this directory.

```sh
git clone https://github.com/jimmyhmiller/meta-meta-coil.git
git clone https://github.com/jimmyhmiller/coil-live.git
git clone https://github.com/jimmyhmiller/safe-coil.git
cd meta-meta-coil
./test.sh --integration
```

The [walkthrough](../examples/live-safe/README.md) shows how the app and host change in a single process and what happens when Safe Coil rejects an edit.
