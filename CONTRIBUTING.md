# Contributing to AXION

[Português (Brasil)](CONTRIBUTING.pt-BR.md)

The community can report problems, propose improvements, and submit changes to public materials. The repository owner decides what is merged into `main`.

## Where to participate

- Use [Issues](https://github.com/build-source/axion/issues) to report bugs, request features, and discuss language proposals. Search for existing issues first.
- Open a [pull request](https://github.com/build-source/axion/pulls) for changes to documentation, `.ax` examples, the standard library, tests, benchmarks, and skills. Work in a fork and your own branch.
- Discuss compiler, runtime, and MCP changes in public issues. Their implementation is maintained in the private compiler repository. The owner evaluates proposals and may implement them, request more details, or close the discussion.

## Report a problem

Include the output of `axion --version`, your operating system, the command, and the expected and observed results. Include a minimal `.ax` reproduction. Remove credentials and personal data from logs.

## Propose a language change

Open an issue before changing the specification. Describe the problem, proposed behavior, and an AXION example. Consider compatibility with existing programs, edge cases, and alternatives. A proposal may require changes to the private compiler before it can ship in a release.

## Submit a public change

1. Fork [axion](https://github.com/build-source/axion) and clone your fork.
2. Create a branch, for example `git switch -c docs/my-improvement`.
3. Make the change and validate applicable files with an installed release. Use `axion check path/to/file.ax` and `axion test tests/axion_app` where relevant.
4. Push the branch to your fork and open a pull request against `build-source/axion:main`. Link the related issue and explain how to validate the change.
5. Address review feedback in the pull request.

Consult the [specification](docs/AXION_SPEC.md) and [AXION skill](skills/axion-language/SKILL.md) for syntax and available features. The protected `main` branch accepts reviewed pull requests.

## Security

For vulnerabilities, consult [SECURITY.md](SECURITY.md). Use the repository's private security channel when available. Avoid publishing exploitable details in public issues.
