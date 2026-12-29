# Part III: Recipes and packaging

This part covers the work that fills most days of a Yocto engineer: describing how a piece of software is fetched, built, split into packages, and patched. It assumes that you know the metadata language and the task engine of [Part II](../part-02-bitbake-internals/00-introduction.md).

It is written for engineers who already edit recipes and want to know why a build passes or fails, instead of copying a recipe that works.

| Chapter | Subject |
|---|---|
| [10. Recipe anatomy](10-recipe-anatomy.md) | The variables that identify a recipe, its sources, its license, and its dependencies |
| [11. Task pipeline](11-task-pipeline.md) | What each standard task reads and writes, and how to add one |
| [12. Classes and build system integration](12-classes.md) | Which class to inherit, prebuilt binaries, and writing your own class |
| [13. Packaging](13-packaging.md) | From the installed tree to packages, scripts, and feeds |
| [14. Sysroots and toolchains](14-sysroots-toolchains.md) | Where headers and compilers come from, tuning, and multilib |
| [15. Patches and devtool](15-patches-devtool.md) | A working cycle for changes to third-party code |
| [16. Language ecosystems](16-language-ecosystems.md) | Python, Rust, Go, and Node.js in an offline build |

Three labs go with this part:

- [Lab 5](../../labs/lab-05-recipe/README.md): package a small program from scratch, one build error at a time.
- [Lab 6](../../labs/lab-06-reusable-class/README.md): move the code that two recipes share into a class.
- [Lab 7](../../labs/lab-07-devtool-patch/README.md): fix a bug with `devtool` and keep the fix as a clean patch.

Chapter 16 is self-study reading in the Core track. The others are covered on days 3 and 4.
