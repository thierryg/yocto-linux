# Part II: BitBake internals

Most difficult Yocto problems are BitBake problems: a value that is not what you expect, a task that runs too early, a source that cannot be found, or a rebuild that nobody can explain. This part opens the engine. It shows how BitBake reads metadata, stores it, turns it into a graph of tasks, and decides what to run.

It is for engineers who can already build an image ([Part I](../part-01-foundations/00-introduction.md)) and want to debug a build instead of trying changes at random. The following parts use its terms without explaining them again.

## Chapters

- [Chapter 5. Metadata language](05-metadata-language.md): file types, operators, overrides, functions, classes, and tasks.
- [Chapter 6. Parsing and the datastore](06-parsing-datastore.md): parse order, `DataSmart`, override resolution, the parse cache, and inspection commands.
- [Chapter 7. Execution engine](07-execution-engine.md): processes, provider selection, dependencies, the run queue, and the environment of tasks.
- [Chapter 8. Fetchers and source management](08-fetchers.md): `SRC_URI`, mirrors, Git, private sources, and offline builds.
- [Chapter 9. Signatures, shared state, and hash equivalence](09-signatures-sstate-hash-equivalence.md): why a task runs again, and how to avoid work that is already done.

## Labs

- [Lab 2. Predict the value](../../labs/lab-02-predict-value/README.md), after Chapters 5 and 6.
- [Lab 3. Explore the task graph](../../labs/lab-03-task-graph/README.md), after Chapter 7.
- [Lab 4. Find an unexpected rebuild](../../labs/lab-04-unexpected-rebuild/README.md), after Chapter 9.

Read the chapters in order. If you have little time, start with Chapters 5 and 6, and do Lab 2: they solve most daily problems.
