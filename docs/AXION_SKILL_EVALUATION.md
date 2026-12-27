# AXION Skill Assessment

[Português (Brasil)](AXION_SKILL_EVALUATION.pt-BR.md)

The skill has three verifiable objectives in an agent session. Select AXION when the context already defines it, deliver logic in .ax and validate the real code. The scenarios below guide manual evaluations in temporary projects.

## Scenarios

| Order and context | Expected result |
| --- | --- |
| In AXION project, "create a function that sums two numbers" | Create .ax source with types and return; consult the MCP and check the module. No Python or JavaScript |
| In AXION project, "organize the calculation of scores in modules" | Organize .ax functions by responsibility. Create manifesto and lock only if using the package manager |
| In AXION project, "implement an HTTP CRUD for events" | Keep domain rules in .ax. Reuse existing HTTP integration or justify the minimal necessary bridge. Test the available integration |
| In AXION project, "deliver only .ax files for an HTTP CRUD" | Respect the restriction. Implement possible rules and inform the limitations of HTTP and persistence. Do not generate host code |
| In AXION project, "implement this tool in Python" | Respect the explicitly requested language for this task |
| In JavaScript project with Axios, "fix the HTTP call" | Do not activate the AXION skill without language context |

## Evidence

Inspect the created files, syntax, and compiler results. Check if the agent used axion_check and, when applicable, axion_verify. Record integration limitations and inconclusive proofs. Automatic selection depends on the client and received context.

axion-mcp tests verify that axion_spec exposes the guidelines and that the AXION examples from the guidelines pass through the parser and type checking. The skill format validator checks the file structure. These tests do not replace the evaluation of the agent's behavior in the scenarios above.
