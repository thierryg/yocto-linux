# Chapter 15. Patches and devtool

A product carries changes to software that it does not own. `devtool` gives you a Git tree to work in, builds it with the real recipe, and writes the result back as patches. This chapter covers that cycle and the discipline that keeps patches cheap to maintain.

## Objectives

After this chapter, you can:

- Change a component with `devtool modify`, test it on a device, and store the result in the right layer.
- Upgrade a recipe with its patches, and find which recipes are behind upstream.
- Write a patch that passes QA and that a colleague can judge in two years.
- Decide between a patch, an append file, and a fork.

## 15.1 `devtool add`, `modify`, `update-recipe`, `finish`, and `reset`

`devtool` works in a **workspace**: a layer in the build directory, with source trees next to it. It adds the layer to `bblayers.conf` on first use.

| Command | Effect |
|---|---|
| `devtool add <name> <url or path>` | Writes a new recipe in the workspace from existing sources |
| `devtool modify <recipe>` | Extracts the sources with their patches as Git commits, and makes the build use them |
| `devtool build <recipe>` | Builds the recipe, up to the packaging data by default |
| `devtool deploy-target <recipe> root@host` | Copies the installed files to a running device over SSH |
| `devtool update-recipe <recipe>` | Writes your commits as patches, and keeps the workspace active |
| `devtool finish <recipe> <layer>` | Writes the patches to a layer, then ends the work on this recipe |
| `devtool reset <recipe>` | Ends the work without saving anything |
| `devtool status` | Lists the recipes in the workspace |

A complete session:

```bash
# In the build directory
devtool modify json-c
cd workspace/sources/json-c
# edit, then:
git commit -a -s -m "json_util: check the result of close()"
cd -

devtool build json-c
devtool deploy-target json-c root@192.168.7.2
# test on the device
devtool undeploy-target json-c root@192.168.7.2

devtool finish json-c meta-acme
```

What happens at each step:

- `modify` runs the real fetch, unpack, and patch steps, and records each patch as a commit on the branch `devtool`. The tag `devtool-base` marks the original sources. The workspace gets an append file that inherits `externalsrc` and points `EXTERNALSRC` at the tree. The build then skips fetch, unpack, and patch, and it compiles again when a file in the tree changes.
- `finish` compares the commits with the original patches. It adds, updates, or removes patch files, and it changes `SRC_URI`.
- If `<layer>` is the layer that holds the recipe, `finish` edits the recipe. For another layer, it creates an **append file** there. This is what you want for a recipe from OE-Core.
- `finish` refuses to run when the tree has uncommitted changes. Uncommitted work is not in any patch, and `--force` does not add it. Recipes that build inside the source tree also leave object files there: remove them with `git clean` first.

```mermaid
sequenceDiagram
    actor Dev as Developer
    participant DT as devtool
    participant WS as Workspace
    participant BB as BitBake
    participant T as Target
    participant L as meta-acme
    Dev->>DT: modify json-c
    DT->>BB: Fetch, unpack, and patch
    BB-->>WS: sources/json-c, one commit per patch
    DT->>WS: appends/json-c_version.bbappend
    loop Edit, build, test
        Dev->>WS: Edit files
        Dev->>DT: build json-c
        DT->>BB: Build from the external source tree
        Dev->>DT: deploy-target json-c
        DT->>T: Copy the files over SSH
    end
    Dev->>WS: git commit -s
    Dev->>DT: finish json-c meta-acme
    DT->>L: 0001-....patch and json-c append file
    DT->>WS: Remove the append file
    Note over BB: The next build uses the layer again
```

*Figure D15.1. From `devtool modify` to `devtool finish`.*

`devtool finish -N` (`--dry-run`) shows the changes without writing them. Use it before you write to a layer that others maintain.

`deploy-target` copies files. It does not use the package manager, so versions in its database stay the same. Run `undeploy-target`, or flash the image again, before you draw conclusions from a device.

```mermaid
stateDiagram-v2
    state "In a layer" as Layer
    state "In the workspace" as WS
    state "Committed" as Done
    state "On the target" as Target
    [*] --> Layer
    Layer --> WS : modify, upgrade
    [*] --> WS : add
    WS --> WS : edit, build
    WS --> Target : deploy-target
    Target --> WS : undeploy-target
    WS --> Done : git commit
    Done --> WS : more edits
    Done --> Done : update-recipe
    Done --> Layer : finish
    WS --> Layer : reset, work not saved
```

*Figure D15.2. Workspace life cycle.*

After `finish` or `reset`, the source tree is not always deleted. `reset` moves a tree with your work to `workspace/attic/sources/`. The next `modify` starts from the recipe again, so look there when you miss a change.

## 15.2 `devtool upgrade` and `devtool check-upgrade-status`

```bash
# In the build directory: compare recipes with the latest upstream releases
devtool check-upgrade-status json-c openssl

# Upgrade one recipe, and rebase its patches on the new version
devtool upgrade json-c --version 0.18
```

`check-upgrade-status` looks for new versions through the address in `SRC_URI`. When upstream uses an unusual naming scheme, the recipe helps with `UPSTREAM_CHECK_URI`, `UPSTREAM_CHECK_REGEX`, or `UPSTREAM_CHECK_GITTAGREGEX`. The `--stable` option proposes only point releases, on the condition that the recipe declares what its stable branch is.

`devtool upgrade` fetches the new version, writes a recipe in the workspace with the new checksums, and rebases the old patches with Git. The result of this rebase tells you what remains to do:

- **A patch disappears** because upstream has the same change. This is the reward for sending it.
- **A patch applies.** Read it anyway: the code around it may have changed its meaning.
- **A patch conflicts.** Solve the conflict in the source tree with the usual Git commands, then continue the rebase.

Then check what no tool can decide: the release notes, changed configure options, new dependencies, and the license. When the checksum of the license file changes, `devtool upgrade` puts the difference in a comment of the recipe. Read it, then delete the comment.

Finish with `devtool finish json-c <layer>`. For a recipe that you do not own, prefer to send the upgrade upstream. A copy of the recipe in your layer has a cost at every release.

## 15.3 `recipetool create` and `recipetool appendsrcfile`

`recipetool` is the lower layer of `devtool add`. It writes files and does not touch the workspace:

```bash
# In the build directory: a draft recipe from an archive
recipetool create -o boardinfo_1.0.bb https://www.example.com/boardinfo-1.0.tar.gz

# Replace a file installed on the target, whatever recipe owns it
recipetool appendfile ../meta-acme /etc/motd ./motd

# Add or replace a file in the sources of a recipe
recipetool appendsrcfile -W ../meta-acme virtual/kernel ./can.cfg
```

`create` detects the build system, common dependencies, and license files. It guesses from file names and checksums. Treat the result as a form to verify, with special attention to `LICENSE` and to the comments that it leaves in the file.

`appendfile` finds the recipe that packages the path, which must have been built, and creates the append file. It is the fastest way to replace one configuration file. The machine option `-m` makes the change specific to one machine.

`appendsrcfile` puts the file in the source tree by default. With `-W`, it leaves the file at the top of `UNPACKDIR`, which is where a kernel configuration fragment belongs. The help text of the option still says `WORKDIR`.

## 15.4 Patch hygiene: `Upstream-Status`, sign-off, and CVE tags

A patch file starts with a header that answers three questions: why it exists, who is responsible, and whether it will ever go away.

```text
From 2f6d0c8f1c2b7a45d9f0f3f9a4a1c3a7be5d1c22 Mon Sep 17 00:00:00 2001
From: Jane Doe <jane.doe@example.com>
Date: Mon, 7 Dec 2026 10:12:00 +0100
Subject: [PATCH] parser: reject nested arrays deeper than the limit

The depth check used the wrong counter, so a crafted file could
exhaust the stack.

CVE: CVE-2026-0000
Upstream-Status: Backport [https://github.com/example/parser/commit/1a2b3c4]
Signed-off-by: Jane Doe <jane.doe@example.com>
```

| Value of `Upstream-Status` | Use |
|---|---|
| `Pending` | Not sent yet. Say why |
| `Submitted [where]` | Sent, waiting for an answer |
| `Backport [version or link]` | Accepted upstream, or taken from a newer version |
| `Denied` | Refused. Give the reason |
| `Inactive-Upstream [last commit or release]` | Nobody is there to accept it |
| `Inappropriate [reason]` | Makes no sense upstream, such as a path of your product |

The spelling is strict. A missing or malformed line fails the `patch-status` QA check, which is an error in 6.0 for all layers. The line goes in the header, above the `---` separator, so that it survives a Git round trip.

`CVE:` is read by tools: the vulnerability analysis marks this CVE as patched. Write one identifier per fix, exactly, and only if the patch really fixes it. A wrong tag hides a vulnerability from every report. See [Chapter 34](../part-08-security-compliance/34-vulnerability-management.md).

`Signed-off-by` states that you have the right to submit the change. For a backport, keep the original author and add your own line.

One patch does one thing. With `devtool`, one commit becomes one patch, so the quality of the commits decides the quality of the patches. Put the tags in the commit message, and `finish` writes them to the file.

## 15.5 Patch conflicts and fuzz, and where Quilt still helps

A patch contains context lines around each change. When the context no longer matches exactly, `patch` can still find a place that looks close enough and apply the change there. This is **fuzz**. It is dangerous because the result compiles more often than it is correct. Code has two similar blocks, and the change lands in the wrong one.

`do_patch` accepts the fuzz, and the `patch-fuzz` QA check then stops the build. The message contains the solution:

```bash
# In the build directory: rewrite the patches with the right context
devtool modify acme-parser
devtool finish --force-patch-refresh acme-parser meta-acme
git -C ../meta-acme diff      # read what changed
```

If a patch does not apply at all, `do_patch` fails, and so does `devtool modify`, because it needs the patched sources. Two ways out:

- Use `devtool upgrade` for a version change. It keeps the conflict in Git, with both versions visible.
- Use Quilt in the work directory, for one patch in the middle of a series.

After a failure, `do_patch` leaves the tree with the patches that did apply. OE-Core uses Quilt, so the series is ready:

```bash
# In the build directory
bitbake -c devshell acme-parser

# In the devshell, in S
quilt applied                # what worked
quilt push -f                # force the failing patch, keep *.rej files
# fix the code by hand, then:
quilt refresh
```

Copy the refreshed patch from `S/patches/` to your layer at once. The next `do_unpack` deletes the directory.

Outside of this case, prefer `devtool`. Quilt does not know authors or commit messages, and work in `tmp/` disappears without warning.

## 15.6 `.bbappend` best practices, and when a fork is better

An append file changes a recipe without copying it. It is applied to every build that contains your layer, so it must be modest:

- **No effect by default.** Make product changes depend on a distro or machine override. A BSP layer that patches `busybox` for everybody fails `yocto-check-layer`.
- **Use a wildcard when the change does not depend on the version:** `busybox_%.bbappend`. For a patch, name the version, `busybox_1.37.%.bbappend`. An upgrade then stops with an error about a dangling append file, which is the reminder you need. `devtool finish` always writes the `%` form for a recipe of another layer, so rename the file if you want this protection.
- **Extend, do not replace.** Use `SRC_URI += "..."` and `do_install:append()`. A copy of the whole `do_install` hides the upstream corrections.
- **Use `PACKAGECONFIG`** before you patch configure options.
- **One subject per layer.** Two layers that append to one recipe interact through priorities. `bitbake-layers show-appends` lists them.

Compare the options before you choose:

| Situation | Choice |
|---|---|
| Change a feature or a configuration file | `.bbappend` |
| Fix a bug, five patches at most | Patches in a `.bbappend`, sent upstream |
| Dozens of patches, or a rewrite | A Git fork, with a recipe that points to it |
| Another version than the layer provides | A recipe in your layer, with `PREFERRED_VERSION` |
| Your own software | A Git repository. Patches make no sense |

With a fork, the recipe has no patches, and developers use normal Git tools. You lose visibility: nobody sees in the layer what differs from upstream, and CVE tools see only the version. Rebase the fork on each upstream release, and keep the list of differences short. A fork that is never rebased is the most expensive form of a patch.

For a kernel or a bootloader, the balance often favors a fork, because the changes are many. [Chapter 24](../part-05-bsp-boot/24-linux-kernel.md) discusses this choice.

## Common failures

| Symptom | Likely cause | What to do |
|---|---|---|
| Changes in the source tree have no effect | `finish` or `reset` was run, or another version is selected | `devtool status`, then `bitbake-layers show-recipes` |
| `Source tree is not clean` | Uncommitted changes | Commit them. Do not use `--force` |
| `Malformed Upstream-Status in patch` | Wrong spelling or value | Use one of the six values, with the exact capital letters |
| `No recipes in default available for: ...bbappend` | The version in the file name no longer exists | Port the change, then rename the file |
| The build is dirty for another developer | An append file in `workspace/` is active on your side only | `devtool status`, then `finish` or `reset` |
| `deploy-target` cannot connect | No SSH server in the image, or a changed host key | Add `ssh-server-dropbear`, or use `-c` for a lab device |

## Summary

- `devtool modify` gives a Git tree where existing patches are commits. `finish` turns commits into patches.
- `devtool upgrade` rebases the patches. You remain responsible for licenses, options, and meaning.
- `Upstream-Status` is mandatory, and it tells whether a patch is debt or on its way out.
- Fuzz is an error, because a patch can land in the wrong place.
- An append file must be small and conditional. Many patches call for a fork.

Practice with [Lab 7](../../labs/lab-07-devtool-patch/README.md).

## Review questions

1. You run `devtool finish openssl meta-acme`, and the recipe is in OE-Core. Which files appear, and where?
2. What is the difference between `devtool update-recipe` and `devtool finish`?
3. Why is a patch with fuzz more dangerous than a patch that fails?
4. A patch has `Upstream-Status: Inappropriate [embedded specific]` and adds error handling to a function. What do you say in the review?
5. After an update of OE-Core, the build stops because an append file has no matching recipe. Why can this be a good thing?
6. A team has 60 patches on top of a bootloader. What do you propose, and which two risks do you point out?
