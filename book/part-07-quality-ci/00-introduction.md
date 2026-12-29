# Part VII: Quality, test, and CI

A build that ends without an error proves little. The package may contain a path of the build host, the service may not start, and the next build may give a different result. This part describes the checks that OE-Core offers for each of these risks, and how to run them on every change without waiting hours.

It is written for the engineers who maintain the product layers and the build infrastructure. You need the task pipeline and packaging from [Part III](../part-03-recipes-packaging/00-introduction.md), and above all signatures and shared state from [Chapter 9](../part-02-bitbake-internals/09-signatures-sstate-hash-equivalence.md).

- [Chapter 29. Build quality](29-build-quality.md): static QA checks, build history, reproducibility, and build statistics.
- [Chapter 30. Automated testing](30-automated-testing.md): package tests, image tests on QEMU and on hardware, and tests of the SDK and of the build system.
- [Chapter 31. Continuous integration](31-continuous-integration.md): pipelines, shared caches and their trust boundaries, runners, and the rebuild of past releases.

Two labs go with this part. [Lab 13](../../labs/lab-13-image-test/README.md) adds a test of your own to an image. [Lab 14](../../labs/lab-14-ci-cache/README.md) writes the pipeline files and measures what a shared cache saves.
