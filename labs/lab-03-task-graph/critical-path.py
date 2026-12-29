#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Find the critical path in a task-depends.dot file written by "bitbake -g".

Without --buildstats, every task weighs 1: the result is the longest chain.
With --buildstats, a task weighs the time recorded by the buildstats class. A
task that did not run, because shared state covered it, weighs 0. A setscene
task counts for the task that it replaces.
"""

import argparse
import re
import sys
from pathlib import Path

NODE = re.compile(r'^"(?P<task>[^"]+)" \[label="(?P<pn>\S+) \S+\\n(?P<version>[^\\]*)\\n')
EDGE = re.compile(r'^"(?P<task>[^"]+)" -> "(?P<dep>[^"]+)"$')
ELAPSED = re.compile(r"^Elapsed time: ([0-9.]+) seconds", re.M)


def read_graph(path):
    """Return {task: set of tasks it depends on} and {task: work directory name}."""
    depends, folders = {}, {}
    for line in path.read_text(encoding="utf-8").splitlines():
        if match := EDGE.match(line):
            depends.setdefault(match["task"], set()).add(match["dep"])
            depends.setdefault(match["dep"], set())
        elif match := NODE.match(line):
            task = match["task"]
            depends.setdefault(task, set())
            epoch, version = match["version"].split(":", 1)
            folders[task] = f"{match['pn']}-{epoch + '_' if epoch else ''}{version}"
    return depends, folders


def read_weights(depends, folders, stats):
    """Return the weight of each task: 1, or the recorded time in seconds."""
    if stats is None:
        return dict.fromkeys(depends, 1)
    weights = {}
    for task in depends:
        total = 0.0
        name = task.rsplit(".", 1)[1]
        for variant in (name, name + "_setscene"):
            file = stats / folders.get(task, "") / variant
            if file.is_file():
                total += sum(float(t) for t in ELAPSED.findall(file.read_text()))
        weights[task] = total
    return weights


def longest_path(depends, weights):
    """Visit the tasks in dependency order and keep the heaviest way to each one."""
    left = {task: len(deps) for task, deps in depends.items()}
    users = {task: [] for task in depends}
    for task, deps in depends.items():
        for dep in deps:
            users[dep].append(task)
    ready = sorted(task for task, count in left.items() if count == 0)
    cost, previous = {}, {}
    while ready:
        task = ready.pop()
        best = max(sorted(depends[task]), key=lambda dep: cost[dep], default=None)
        previous[task] = best
        cost[task] = weights[task] + (cost[best] if best else 0)
        for user in users[task]:
            left[user] -= 1
            if left[user] == 0:
                ready.append(user)
    if len(cost) != len(depends):
        sys.exit("error: the graph has a loop")
    path, task = [], max(sorted(cost), key=cost.get)
    total = cost[task]
    while task:
        path.append(task)
        task = previous[task]
    return total, path[::-1]


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("dotfile", type=Path)
    parser.add_argument("--buildstats", type=Path, metavar="DIR",
                        help="tmp/buildstats/<date> of the build to analyze")
    args = parser.parse_args()
    if args.buildstats and not args.buildstats.is_dir():
        parser.error(f"{args.buildstats} is not a directory")

    depends, folders = read_graph(args.dotfile)
    if not depends:
        parser.error(f"{args.dotfile} holds no task")
    weights = read_weights(depends, folders, args.buildstats)
    total, path = longest_path(depends, weights)

    recipes = {task.rsplit(".", 1)[0] for task in depends}
    print(f"Recipes: {len(recipes)}  Tasks: {len(depends)}  "
          f"Dependencies: {sum(len(deps) for deps in depends.values())}")
    if args.buildstats:
        print(f"Critical path: {total:.1f} s of {sum(weights.values()):.1f} s of task time")
        path = [task for task in path if weights[task] > 0]
    else:
        print(f"Critical path: {len(path)} tasks")
    for task in path:
        print(f"{weights[task]:8.1f}  {task}" if args.buildstats else f"  {task}")


if __name__ == "__main__":
    main()
