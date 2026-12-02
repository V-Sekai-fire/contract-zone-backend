---
authors: K. S. Ernest (iFire) Lee <ernest.lee@chibifire.com>
state: proposed
discussion: https://github.com/V-Sekai-fire/contract-zone-backend/pull/139
labels: rebac, trust-levels, uploads, moderation, oidc, no-email
---

# 0046 Trust-level upload rights: the Stack Overflow / Discourse model as ReBAC earned relations

## Context

Two constraints converge on one design.

First, **there is no budget for transactional email.** SendGrid and every
equivalent provider are out. The product therefore cannot send a confirmation
message, a password-reset link, a magic-login link, or an email notification.
Any flow that assumes an outbound email is unbuildable here. This is a hard
budget constraint, not a preference.

Second, **identity is federated.** Login is client-side OIDC + PKCE against
Discord, Google, and GitHub (the heavy Uro edge is deleted and auth moves
client-side), with passkeys / WebAuthn as the local option. Those providers
already verify a user's email at no cost to us. Email verification still
happens — it happens at the provider and arrives as a claim, not as something
we send.

That removes the in-app email-confirmation flow (deleted separately: the
`confirm-email` route and the `email_confirmed_at` login gate). But it leaves a
real question the confirmation flow answered badly: a brand-new, zero-cost
account must not be able to upload arbitrary content or moderate others on day
zero. In VR the **asset-upload and publish rights** are the ones that must be
gated — a fresh account spraying content or griefing is the threat, not a fresh
account looking around.

Blocking *access* on a verification step was the wrong gate, and it needed email
we cannot send. The right gate is on *contribution*. And since email can no
longer be the thing that raises trust, trust has to be earned by other means.

## Decision

Adopt the Stack Overflow / Discourse **progressive-trust** model, expressed as
hidama ReBAC earned relations:

- **Access is ungated.** Anyone who signs in via OIDC can explore and join
  public zones.
- **Contribution, upload, publish, and moderation are gated by an earned trust
  level.** A verified email (the OIDC claim) is one input signal among several;
  it is never a doorway and it never requires us to send anything.
- Trust is **earned, threshold-switched, and losable** — the Discourse
  behaviour: cross a threshold and an ability turns on; fall below a
  sustained-activity requirement and it turns off.

### Ways to increase trust (without sending anything)

Every signal below is observable in-platform or arrives as a free OIDC claim.
None requires an email. This is the direct answer to "we still need ways to
increase trust."

- **Verified email claim** — from the OIDC provider, which already verified it.
  The baseline signal, not a doorway.
- **Passkey / WebAuthn enrolled** — a stronger identity binding than an email
  address; worth more than the email claim.
- **Multiple linked providers** — linking, say, Discord *and* GitHub raises
  identity assurance and makes sybil accounts costlier.
- **Account tenure** — age in days.
- **Accepted contributions** — uploads that passed bake / moderation; the core
  "you have shown you add value" signal.
- **Engagement** — sessions, time present in zones, interactions (the Discourse
  "posts read / topics entered" analogue for a 3D world).
- **Clean record** — no upheld flags in a recent window; upheld flags push trust
  down.
- **Vouching / invites** — an existing higher-tier member vouches for or invites
  a newcomer (web-of-trust, Discourse's invite model), granting a head start
  that is withdrawn if the newcomer misbehaves, with the voucher's own standing
  on the line.
- **Staff grant** — explicit manual promotion to any level.

### The ladder (mapped to VR)

| Level | Earned by | Unlocks |
|---|---|---|
| TL0 Visitor | OIDC sign-in | explore, join public zones. No upload, no publish. |
| TL1 Verified | verified-email claim or passkey, plus minimal activity | rate-limited upload to own sandbox; report / flag. |
| TL2 Contributor | accepted contributions + tenure, no recent upheld flags | publish assets to shared spaces; invite / vouch. |
| TL3 Trusted | sustained activity (losable) | flag-to-hide over lower tiers; wiki-edit shared content; higher limits. |
| TL4 Staff | explicit grant | edit / remove any content; ban. The internal console's scope. |

This mirrors Discourse TL0–TL4 (built by Stack Overflow's co-founder) and the
Stack Overflow reputation-privilege ladder. Codidact's refinement — abilities
earned and suspended independently rather than bundled into one scalar — is the
target shape for the ability rules below.

### ReBAC / Datalog shape

Trust is not a stored column; it is derived, which is what makes it losable for
free.

- **EDB signals (facts):** `email_verified(u)`, `passkey_enrolled(u)`,
  `linked_providers(u, n)`, `account_age_days(u, d)`, `accepted_uploads(u, n)`,
  `engagement(u, score)`, `upheld_flags(u, n, window)`, `vouched_by(u, v)`,
  `staff_grant(u, level)`.
- **IDB trust level (rule), illustrative:**
  `trust_level(u, 2) :- accepted_uploads(u, N), N >= k, account_age_days(u, D), D >= d, not recent_flags(u).`
- **Ability rules (Codidact-style, per ability):**
  `can_upload(u) :- trust_level(u, L), L >= 1.`
  `can_publish_shared(u) :- trust_level(u, L), L >= 2.`
  `can_flag_hide(u) :- trust_level(u, L), L >= 3.`
- **Enforcement:** the ability check runs inside the strict-serializable commit
  that performs the upload / publish / moderation mutation — the same path as
  every other authority check.
- **Demotion is free:** when a sustained-activity fact lapses or an upheld flag
  lands, the derived `trust_level` simply stops holding on the next evaluation.
  No separate revocation path, no cron, no email.

Moderation reuses the existing report / `BLOCKS` / ban design: a report is a
relation; staff act through guarded commits from the console (TL4); a ban is
role / authority revocation, which is again a fact change the derived abilities
respond to.

## Consequences

- **No outbound email anywhere.** No confirmation, no password reset (there are
  no local passwords — OIDC and passkeys only), no magic links, no email
  notifications. Notifications, where needed, are in-app relations.
- **The confirm-email route and the `email_confirmed_at` access gate are
  removed** (separate change); `email-verified` survives only as a trust signal
  fed by the OIDC claim.
- **Abuse resistance moves from "verify an email we send" to "earn trust over
  observable activity,"** which is both cheaper (zero email) and a better fit for
  the real threat (content abuse, not account existence).
- **The trust ladder is the earned-role layer** the ReBAC and moderation plans
  were missing. It adds no new tool — only more relations and rules in the engine
  that already holds authority.
- The exact thresholds (`k`, `d`, activity and flag windows, the demotion window)
  are tuning, deferred to implementation; Discourse's defaults (for example its
  100-day TL3 window) are the starting reference.

## References

- Stack Overflow, "Membership has its privileges" — reputation-gated privileges.
- Discourse, "Understanding Discourse Trust Levels" and the Trust Level
  Permissions Reference — TL0 through TL4.
- Codidact, "The Thinking Behind Codidact's Abilities System" — per-ability
  earned and suspendable.
