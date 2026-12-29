# About this book

This book is a technical reference on the Yocto Project build system, and the text of a training course. It explains how the tools work, not only which command to type, so that you can predict the effect of a change before you build it.

## Audience

The book is for embedded Linux system engineers who maintain a Yocto-based product, or who are about to own one. You need:

- The Linux command line, shell scripting, and Git
- The basics of cross-compilation, and of Make, CMake, or Meson
- A working knowledge of a bootloader, the kernel configuration, and the device tree
- Enough Python to read a class or a test case

You do not need previous experience with OpenEmbedded. The book does not teach kernel driver development, C programming, or electronics.

## How to read it

| Part | Subject | Read it when |
|---|---|---|
| [I](part-01-foundations/00-introduction.md) | Foundations | You start, or you last used Yocto before 5.3 |
| [II](part-02-bitbake-internals/00-introduction.md) | BitBake internals | You want to understand what is rebuilt, and why |
| [III](part-03-recipes-packaging/00-introduction.md) | Recipes and packaging | You write or fix recipes |
| [IV](part-04-layers-distro-machine-image/00-introduction.md) | Layers, distro, machine, and image | You structure a product |
| [V](part-05-bsp-boot/00-introduction.md) | BSP and boot | You bring up a board |
| [VI](part-06-application-development/00-introduction.md) | Application development | You support application developers |
| [VII](part-07-quality-ci/00-introduction.md) | Quality, test, and CI | You automate builds and tests |
| [VIII](part-08-security-compliance/00-introduction.md) | Security and compliance | You ship a product to customers |
| [IX](part-09-production-maintenance/00-introduction.md) | Production and maintenance | You keep a product alive for years |
| [X](part-10-capstone/00-introduction.md) | Capstone project | You want to combine everything |

Parts I to IV build on each other: read them in order. The next parts are independent, and each introduction names the chapters that it assumes.

Each chapter has the same structure: objectives, numbered sections, a table of common failures, a summary, and review questions. The answers are in Appendix G. When you have a problem to solve, start with the failure tables, or with [Appendix D](appendices/d-troubleshooting.md), which sorts them by symptom.

The [labs](../labs/README.md) are part of the course. Reading about signatures or packaging does not replace the experience of a build that does something unexpected. All labs run in QEMU, except the board steps of Lab 11.

## Conventions

Variables, tasks, classes, and file names appear in `code style`. Tasks are written with their prefix, as in `do_compile`, except in commands, where BitBake expects the short name: `bitbake -c compile busybox`.

Commands show the directory where they run, in the text or in a comment. In the labs, `$LABS` is the path to the `labs/` folder. The fictional company Acme owns the examples: `meta-acme`, `acme-agent`, and `example.com` do not exist.

Figures have an identifier: `D` for a diagram and `I` for an illustration, followed by the number of the chapter. Object diagrams show named instances in the form `instance : Type`.

Four callouts appear in the text:

> **Note:** A detail or a tip that you can skip at first reading.

> **Warning:** A risk for your data, your build, or your product.

> **Legacy LTS (5.0):** What differs in Scarthgap, the previous long-term support release.

> **Next release (6.1):** What changes in Blacksail.

## Baseline

The text, the examples, and the labs use **Yocto Project 6.0 (Wrynose)** with BitBake 2.18. This release is supported until April 2030. The facts were checked in the sources of 6.0.5, not only in the manuals.

Software versions, dates, and default values change with point releases. When the book and your sources disagree, believe your sources: `grep` in OE-Core and `bitbake-getvar` give the final answer. The [official documentation](https://docs.yoctoproject.org/) is the reference for the complete list of variables and options.

## Building the PDF

The sources are Markdown files. The script `tools/md2pdf.py` converts them to PDF. It needs Python 3.10 or later, Pandoc, WeasyPrint, and the Mermaid command-line tool with a Chrome or Chromium browser.

```bash
# At the root of the repository
pip install -r tools/requirements.txt
npm install --prefix tools

python3 tools/md2pdf.py all --check      # Check links, figures, and sections
python3 tools/md2pdf.py book             # Reference book
python3 tools/md2pdf.py book --part 2    # One part only
python3 tools/md2pdf.py slides           # One deck for each part
python3 tools/md2pdf.py slides --notes   # The same, with the trainer notes
python3 tools/md2pdf.py labs             # Lab handbook with solutions
python3 tools/md2pdf.py labs --no-solutions
```

The results go to `build/`, which Git ignores.
