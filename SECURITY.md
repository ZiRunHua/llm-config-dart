# Security policy

## Reporting a vulnerability

Please keep sensitive reports out of public issues, discussions and pull requests. If private reporting is enabled, use [Report a vulnerability](https://github.com/ZiRunHua/llm-config-dart/security/advisories/new). If the form is unavailable, ask the [maintainer](https://github.com/ZiRunHua) for a private channel without disclosing any details.

Include the package and SDK versions, expected and actual behavior, potential impact and a minimal reproduction with fictional data. Remove credentials, private URLs, customer identifiers and original configuration files.

## Handling configuration in a host

- Both packages work offline. The host decides whether to trust a configuration, access a credential or send a request. Validate the destination and protocol against the host's policy before using credentials. A syntactically valid base URL can still identify an untrusted service.
- Keep secrets in the host's secure storage. Store only an opaque reference in `credentialRef`. Configuration exports include connection URLs, identifiers and references. Protect exported files and avoid logging them.
- Use a new connection ID when the recipient changes and explicitly authorize credentials for that recipient. Never reuse deleted IDs for other objects. Verify imported references before associating them with local secrets.
- Read original JSON with `decodeConfigJson` to catch duplicate keys. Treat a malformed, deleted or disabled selection as a repair request. Falling back to the default can send data to a different recipient.
- Keep labels, purpose names and error paths free of secrets. Share only redacted diagnostics and synthetic examples.
