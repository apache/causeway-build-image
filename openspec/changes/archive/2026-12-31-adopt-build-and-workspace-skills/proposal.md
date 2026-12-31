## Why

A fresh clone of apache/causeway-build-image lacks the reviewed workflow already used in core and the viewer.
Step 4a of [CAUSEWAY-4088](https://issues.apache.org/jira/browse/CAUSEWAY-4088) brings that workflow here with local verification instructions.

## What Changes

- Vendor the pilot files and notices at a recorded commit.
- Add local guidance so contributors can use the Docker build and offline smoke checks for image changes and keep publishing separate.
- Check discovery and independent updates alongside the other step 4a consumer.

## Capabilities

### New Capabilities

- `build-image-agent-skills` covers local discovery, verification and controlled updates.

### Modified Capabilities

None.

## Impact

Existing files and contributor commands stay unchanged.
OpenSpec is optional and its CLI is needed only for OpenSpec operations.
