# Part VI: Application development

A platform team ships images. Application developers need something else: a toolchain that matches the image, headers of the exact library versions, and a debugger that finds its symbols. This part covers both sides of that contract. It explains what an SDK contains, which SDK workflow fits which team, and how to debug, trace, and profile software on a target that has little storage and no compiler.

It is written for engineers who own the platform and support application teams. You need the notions of sysroot and packaging from [Part III](../part-03-recipes-packaging/00-introduction.md), and a working image from [Part IV](../part-04-layers-distro-machine-image/00-introduction.md).

- [Chapter 27. SDK and extensible SDK](27-sdk.md): what the installers contain, how to customize them, and how to keep them in step with the images in the field.
- [Chapter 28. Debugging and profiling](28-debugging-profiling.md): debug packages, remote sessions with `gdbserver`, IDE integration, tracing tools, core dumps, and the build itself.

Practice both chapters with [Lab 12](../../labs/lab-12-sdk-debug/README.md): you build an SDK, compile a program with it, and stop at a breakpoint on the target.
