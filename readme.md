# Byte Pair Encoding in different languages

I was toying with implementing BPE in Swift, then got curious how fast it is compared
to other languages, and made a few translations. Most of them were translated mechanically
using AI assistants, then edited and optimised a bit manually.

The program spends almost all its time walking and mutating an array of UInt16 
(or whatever substitute when UInt16 isn't available) and updating some hash tables.
So the main differences are in hash table implementations, and also in how nullable / optional
types are represented and handled.

Compared on a 1000000 byte file (enw6):

| Language      | Time, s    | Max Memory, MB |
| ------------- | ---------- | -------------- | 
| Blood         |  36        |   18           |
| Swift         |  41        |   34           |
| Goose*        |  49        |   15           |
| Rust          |  49        |   20           |
| C#            |  62        |   86           |
| Python + Numba|  96        |  218           |
| Goose         | 101        |   17           |
| D             | 106        |   37           |
| Java fastutil | 153        |  236           |
| Kotlin*       | 162        | 2057           | 
| Go            | 178        |   35           |
| Kotlin        | 201        | 1070           |
| Java          | 262        |  725           |
| C++           | 270        |   27           |
| Python + PyPy | 363        |  178           |
| OCaml         | 600        |   90           |
| Scala         | 941        |  977           |
| Python        |6243        |   81           |

(there's also a multithreaded version in Swift that ran in 22 s)

How the programs were built:

````
// Swift version 6.3 (swift-6.3-RELEASE)
// Target: x86_64-unknown-linux-gnu
> swiftc -O bpe_st.swift -o bpe_st

// rustc 1.99.0 (b940084d7 2026-09-28) (Arch Linux rust 1:1.99.0-1)
> rustc -O -o bpers bpe.rs

// Blood 0.0.26
> blood build -o bpeblood

// dotnet 10.0.109
> dotnet publish -c Release -r linux-x64 --self-contained

// LDC - the LLVM D compiler (1.42.0-symgc3):
//  based on DMD v2.112.1 and LLVM 21.1.8
> ldc2 -O2 --release bpe.d -ofbped

// g++ (GCC) 14.1.1 20240522
// also tried clang, it's not faster
> g++ -std=c++17 -O2 -o bpecpp bpe.cpp

// go version go1.22.5 linux/amd64
> go build bpe.go

// kotlinc-jvm 2.0.0 (JRE 22.0.1+8)
> kotlinc bpe.kt -include-runtime -d bpekt.jar
 
// Scala 3.2.2, JVM
> scala-cli package bpe.scala -o bpe-scala.jar

// Python 3.14.6

// pypy:
//Python 3.11.15 (194f9f44b505, May 27 2026, 10:45:44)
// [PyPy 7.3.23 with GCC 16.1.1 20260430]

// Running Kotlin and Scala programs:
// OpenJDK 64-Bit Server VM (build 22.0.1+8, mixed mode, sharing)
> java -jar program.jar enw6

// For Kotlin* :
> java -server -XX:+UseShenandoahGC -Xms2G -Xmx2G -jar bpekt.jar enw6

// OCaml 5.2.0
> ocamlopt -o bpeocaml -O2 bpe.ml

// Goose goose v2026.4-11-ga12523f2 (runtime d521138194f1), compiles via GCC
> ./goose build bpe.goose -O2
// Goose* uses a slightly different hash table implementation, not stdlib.

// OS: Manjaro Linux x86_64
// Kernel: 7.2.9-1-MANJARO #1 SMP PREEMPT_DYNAMIC
// CPU: Intel i7-10710U (12) 
````

I/O buffering and some unused computations are remnants of the original program that 
was made to analyse a 100 MB file. Some translations skip the buffering, but at least keep
computing the output histogram.

