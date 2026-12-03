# Offline field-agent onboarding (A2): proposal

*2026-12-03. Not built. It needs the decisions in the last section first, because it puts one person's details on another person's phone.*

## The constraint

A farmer's account cannot be created without a connection: sign-up goes to Firebase Authentication. So "fully offline onboarding" cannot mean creating the account in the field. It can mean capturing the registration and consent in the field, and letting the farmer claim it later.

## Proposed flow

1. A verified agent opens "Register a farmer" and records name, phone number, village, consent, and optionally farm size and land tenure. Works offline.
2. The farmer is read the consent text in their language and confirms on the agent's phone. The record keeps the text version, the time and the agent.
3. When the agent's phone is online, the registration is uploaded. Only that agent and admins can read it.
4. The farmer later signs in with the same phone number (SMS code). A server step matches the verified number, moves the details into the farmer's own account, and removes the agent's access.
5. Registrations nobody claims are deleted after a fixed period.

## What it needs

| Piece | Note |
|---|---|
| "Agent" verification | Same admin approval as experts and lenders |
| `agent_registrations` table, sync and rules | Create and read by the owning agent only; no listing by others |
| Claim step | Must run on the server (Cloud Functions, so the Blaze plan). A phone cannot safely move data between accounts |
| Phone sign-in for the farmer | Already in the app; SMS delivery must be tested in Zimbabwe |
| Shared-device clean-up | Captured registrations must be cleared when the agent signs out, with a warning if unsent |

It also gives the onboarding channel (G9) for free.

## Decisions needed

1. **Is a tick on the agent's phone enough as consent**, or is a signature, photo or SMS confirmation required? Ask the data protection officer (R1).
2. **How long is an unclaimed registration kept?**
3. **Farmers without their own phone:** can a household or neighbour's number be used, and who may then claim?
4. **Blaze plan:** without it the claim step cannot be built safely.
5. **Who approves agents:** Transfarmation, or the contractor who employs them?
