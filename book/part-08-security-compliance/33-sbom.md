# Chapter 33. SBOM

A software bill of materials (SBOM) lists the components of a product and their relations. OE-Core writes one for every image, from the same metadata that built it.

## Objectives

After this chapter, you can:

- Explain what an SBOM is used for, and what a build-time SBOM adds to a scan of the image.
- Read the SPDX 3.0 graph that OE-Core generates.
- Add the kernel configuration, `PACKAGECONFIG`, suppliers, and package URLs.
- Validate the SBOM and store it with the release.

## 33.1 Why an SBOM, and what regulators and customers ask for

An SBOM answers three questions quickly:

- **Vulnerabilities.** "Do we ship the affected version of this library, and in which products?"
- **Licenses.** "What must we publish with this release?"
- **Supply chain.** "Where does this binary come from, and who supplied it?"

The EU Cyber Resilience Act makes an SBOM part of the technical documentation of a product with digital elements. Annex I asks for "a commonly used and machine-readable format covering at the very least the top-level dependencies". It does not name a format, and it does not ask you to publish the SBOM. Section 34.6 gives the dates. Customers often ask for more: all the components, a supplier name, a hash, and a unique identifier for each one.

Two families of tools produce an SBOM:

| Method | Sees | Misses |
|---|---|---|
| Scan of the finished image | Files and package databases | Patches, build options, static libraries, code without a package |
| Generation by the build system | Recipes, versions, patches, options, and dependencies | Code that a recipe vendors without declaring it |

The second method knows that a CVE is fixed by a patch, although the version number did not change. That is why [Chapter 34](34-vulnerability-management.md) builds on it. Its weak point is bundled code: if an application contains a private copy of a library, the SBOM shows only the application. Package the library in its own recipe, or declare the copy.

## 33.2 `create-spdx` and the SPDX 3.0 model

`create-spdx` is in the default `INHERIT_DISTRO`, so a build produces the SBOM without any setting. In 6.0 it writes SPDX 3.0.1 in JSON-LD.

> **Legacy LTS (5.0):** `create-spdx` writes SPDX 2.2 by default, as a set of linked documents in an archive. `create-spdx-3.0` exists as an option. OE-Core 6.0 removed the 2.2 output, so check that the tools of your customers read 3.0 before you migrate.

SPDX 3.0 describes a graph. The nodes are **elements**, each with a URI in `spdxId`. **Relationships** are elements too: they have a type, one source, and a list of targets. OE-Core uses this subset:

```mermaid
classDiagram
    direction LR
    class Element {
        spdxId
        name
        externalIdentifier
    }
    class software_Package {
        software_packageVersion
        software_primaryPurpose
        software_packageUrl
    }
    class software_File {
        software_primaryPurpose
        verifiedUsing
    }
    class build_Build {
        build_buildType
        build_parameter
    }
    class security_Vulnerability
    class simplelicensing_LicenseExpression
    class Relationship {
        from
        relationshipType
        to
    }
    class LifecycleScopedRelationship {
        scope
    }
    class security_Vex {
        fixed, affected, or not affected
    }
    Element <|-- software_Package
    Element <|-- software_File
    Element <|-- build_Build
    Element <|-- security_Vulnerability
    Element <|-- simplelicensing_LicenseExpression
    Element <|-- Relationship
    Relationship <|-- LifecycleScopedRelationship
    Relationship <|-- security_Vex
```

*Figure D33.1. SPDX 3.0 elements used by OpenEmbedded.*

Three points surprise new readers:

- The same class, `software_Package`, describes a recipe, a binary package, a source download, and the root file system. `software_primaryPurpose` tells them apart: `specification` for a recipe, `install` for a binary package, `source` for a download.
- A task is a `build_Build` element. `hasInput` and `hasOutput` relationships connect it to files and packages, which gives the origin of each binary.
- VEX statements are relationships between a vulnerability and a recipe. Their class carries the verdict: `security_VexFixedVulnAssessmentRelationship`, `security_VexAffectedVulnAssessmentRelationship`, or `security_VexNotAffectedVulnAssessmentRelationship`.

A binary package points to its recipe through a `generates` relationship. To go from a file on the target to a CVE, follow file, package, recipe, and VEX statement:

```mermaid
classDiagram
    class recipe["training-cjson : software_Package"] {
        purpose = specification
        version = 1.7.17
        cpe23 = davegamble cjson
    }
    class package["libtraining-cjson1 : software_Package"] {
        purpose = install
        version = 1.7.17
    }
    class build["recipe : build_Build"] {
        buildType = recipe
    }
    class source["source 1 : software_Package"] {
        purpose = source
        downloadLocation = git+https...
    }
    class cve["CVE-2025-57052 : security_Vulnerability"]
    class vex["VEX : NotAffected"] {
        justification = vulnerableCodeNotPresent
    }
    recipe --> package : generates
    build --> package : hasOutput
    build --> source : hasInput
    vex --> cve : from
    vex --> recipe : to
```

*Figure D33.2. SBOM extract for one package (Lab 15).*

## 33.3 Tuning content: kernel configuration, `PACKAGECONFIG`, and package URLs

The default output is compact and reproducible. These variables add detail:

| Variable | Default | Adds |
|---|---|---|
| `SPDX_INCLUDE_KERNEL_CONFIG` | `0` | Each `CONFIG_*` value, as a parameter of the kernel build |
| `SPDX_INCLUDE_PACKAGECONFIG` | `0` | Each `PACKAGECONFIG` feature, enabled or disabled |
| `SPDX_INCLUDE_VEX` | `current` | `all` also records CVEs that upstream fixed long ago, `none` removes VEX data |
| `SPDX_INCLUDE_SOURCES` | `0` | Every source file. Large |
| `SPDX_INCLUDE_COMPILED_SOURCES` | `0` | Only the sources that were compiled. Useful for the kernel |
| `SPDX_INCLUDE_TIMESTAMPS` | `0` | Build times. The output is no longer reproducible |
| `SPDX_PRETTY` | `0` | Indented JSON, for reading |

A distro policy could be:

```bitbake
# conf/distro/acme.conf
SPDX_INCLUDE_KERNEL_CONFIG = "1"
SPDX_INCLUDE_PACKAGECONFIG = "1"

# Namespace of the generated identifiers: use a domain that you control
SPDX_UUID_NAMESPACE = "sbom.acme.example"
SPDX_NAMESPACE_PREFIX = "https://sbom.acme.example/spdx"

# Who supplies the packages and the image
SPDX_PACKAGE_SUPPLIER_name = "Acme Devices"
SPDX_PACKAGE_SUPPLIER_type = "organization"
SPDX_IMAGE_SUPPLIER_ref = "SPDX_PACKAGE_SUPPLIER"
```

The first two options are more than documentation. They prove that a vulnerable driver or feature is not in the product, which is what a CVE triage needs.

A **package URL** (purl) identifies a component across tools. OE-Core gives each package `pkg:yocto/<layer>/<recipe>@<version>`. Few vulnerability databases index the `yocto` type, so add the upstream identity when there is one:

```bitbake
# The first item becomes the packageUrl of the package. The others are listed
# as external identifiers.
SPDX_PACKAGE_URLS:append = " pkg:github/davegamble/cjson@v${PV}"
```

For downloads from Git, OE-Core derives a purl for `github.com` on its own. `SPDX_GIT_PURL_MAPPINGS` does the same for a private forge.

## 33.4 Recipe, package, and image documents

Several tasks build the graph step by step:

| Task | Runs for | Document |
|---|---|---|
| `do_create_recipe_spdx` | Recipe | Identity, CPE, and VEX data. Needs no compilation |
| `do_create_spdx` | Recipe | Build, sources, licenses, and output packages |
| `do_create_package_spdx` | Recipe | Runtime dependencies of the packages |
| `do_create_rootfs_spdx` | Image | Packages installed in the root file system |
| `do_create_image_spdx` | Image | Image files, with their hashes |
| `do_create_image_sbom_spdx` | Image | The final SBOM |

The intermediate documents are in `tmp/deploy/spdx/3.0.1/`. They refer to each other by `spdxId`. The last task follows all the links and writes one file that stands alone, next to the image:

```text
tmp/deploy/images/qemuarm64/training-image-qemuarm64.rootfs.spdx.json
```

Two consequences:

- The SBOM contains build dependencies as well. A native tool in the graph is not on the target. Tools that count "components" without looking at the relationships give inflated numbers.
- `do_create_recipe_sbom` writes an SBOM for one recipe and its dependencies without building it: `bitbake -c create_recipe_sbom training-cjson`. It is useful to assess a component before you adopt it.

For a quick look, a few lines of Python are enough:

```python
import json
import sys

with open(sys.argv[1], encoding="utf-8") as f:
    graph = json.load(f)["@graph"]

# Binary packages only: recipes have the purpose "specification"
for e in graph:
    if e.get("type") == "software_Package" and e.get("software_primaryPurpose") == "install":
        print(e["name"], e.get("software_packageVersion"))
```

## 33.5 Validation, storage, and delivery with each release

An SBOM that nobody checks is wrong within a few months. Validate three levels in CI:

1. **Syntax.** The file loads as SPDX 3.0. The SPDX project publishes a JSON schema and a SHACL model for the 3.0.1 version, and validators that use them.
2. **Completeness.** Compare the packages of the SBOM with the image manifest. Check that no component has an empty version, license, or supplier.
3. **Truth.** Pick some components on a running target, and find them in the SBOM, with their version.

Then treat the SBOM as a release artifact:

- Store it with the exact image that it describes. The image files in the SBOM carry a SHA-256 hash: use it to prove the link.
- Sign it, with the same care as the image. An SBOM that anybody can edit proves nothing.
- Keep it as long as you support the product. A new CVE must be searched in **old** releases, without rebuilding them.
- Decide who receives it. The full document reveals the names of internal components and layers. Some companies deliver it under a non-disclosure agreement and publish only a VEX or a license list.

> **Warning:** Do not edit an SBOM by hand to please a scanner. Fix the recipe, so that the next build is right too.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| A known library is not in the SBOM | It is vendored in another component | Write a recipe for it, or declare it with an extra purl and `CVE_PRODUCT` |
| A customer tool rejects the file | It only reads SPDX 2.x or CycloneDX | Agree on a format, and convert in the release job |
| The SBOM differs between two identical builds | Timestamps or build variables are included | Set `SPDX_INCLUDE_TIMESTAMPS` and `SPDX_INCLUDE_BUILD_VARIABLES` to `0` |
| The SBOM is hundreds of megabytes | `SPDX_INCLUDE_SOURCES` is set for all recipes | Limit it to the kernel with a `:pn-` override |
| Components appear that are not on the target | Build dependencies are part of the graph | Filter on `software_primaryPurpose` and on the relationships |

## Summary

- A build-time SBOM knows patches and options that a scan cannot see.
- OE-Core 6.0 writes SPDX 3.0.1 by default: elements, relationships, builds, and VEX statements in one graph.
- Kernel configuration and `PACKAGECONFIG` data turn the SBOM into evidence for CVE triage.
- The image SBOM is one self-contained file. It also contains the build dependencies.
- Validate, sign, and archive the SBOM with the image, for the whole support period.

Practice with [Lab 15](../../labs/lab-15-sbom-cve/README.md).

## Review questions

1. Why can a scan of the image report a CVE that the build-time SBOM shows as fixed?
2. In the SPDX graph, how do you tell a recipe from a binary package?
3. Which two variables help to prove that a vulnerable option is not in the product?
4. An application bundles its own copy of a JSON parser. What does the SBOM show, and how do you correct it?
5. Why must you keep the SBOM of a release that you no longer build?
