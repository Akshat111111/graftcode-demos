# Architecture — Loyalty Rewards Engine

## 1. Big picture

```text
┌────────────────────────┐        generated Graft (RubyGems)      ┌──────────────────────────────┐
│  Consumer app          │  ───────────────────────────────────▶ │  Graftcode Gateway (gg)       │
│  (any app, e.g. Ruby)  │      ws://localhost:8080/ws            │  ruby:3.3-bookworm container  │
│                        │  ◀─────────────────────────────────── │                               │
│  GraftConfig.host =    │        typed request / response        │  exposes public methods of    │
│  "ws://localhost:8080/ws"│                                      │  LoyaltyRewardsEngine         │
└────────────────────────┘                                        └───────────────┬──────────────┘
                                                                                 │ in-process
                                                                                 ▼
                                                            ┌──────────────────────────────────┐
                                                            │  lib/loyalty_rewards_engine.rb    │
                                                            │  (plain Ruby, no web framework)   │
                                                            └──────────────────────────────────┘
```

There is **no HTTP router, controller or OpenAPI spec**. Gateway inspects the
Ruby module path (`.`), discovers the **public class methods**, and turns them
into a callable Graft.

## 2. Container topology

```text
Dockerfile (runtime)                         docker-compose.yml                 Host
────────────────────────────────────────     ─────────────────────────────────  ────────────────
FROM ruby:3.3-bookworm                        services:                          http://localhost:8080/GV
  ├─ apt: ca-certificates, curl               loyalty-rewards-engine:              → Vision (4 methods)
  ├─ gg  (curl grft.dev/get/gg | sh)            ports:   "8080:80"               ws://localhost:8080/ws
  ├─ bundle install                             command: gg . --runtime ruby        → Graft client
ENV HYPERTUBE_RUBY_RUNTIME_PATH=       (--gatewayName loyalty-rewards-engine    http://localhost:8080/status
    /usr/local/lib/libruby.so            --projectKey …)
EXPOSE 80
CMD ["gg", ".", "--runtime", "ruby"]
```

Port **80** inside the container carries both:

- the **WebSocket** listener (`/ws`) used by generated Graft clients, and
- the **HTTP** surface for Vision (`/GV`), MCP and `/status`.

`HYPERTUBE_RUBY_RUNTIME_PATH` points Hypertube at the MRI shared library so
Gateway can host the Ruby receiver in-process.

## 3. Request lifecycle

```text
consumer: LoyaltyRewardsEngine.earn_points(100.0, "Gold")
      │
      ▼
Graft client serialises call ──ws──▶ Gateway  ──▶ dispatch to Ruby receiver
      │                                                  │
      │                                                  ▼
      │                                   LoyaltyRewardsEngine.earn_points(100.0, "Gold")
      │                                     └─ private multiplier_for("Gold") => 2.0
      │                                     └─ (100.0 * 2.0).round => 200
      │                                                  │
      ◀───────────────── 200 (Integer) ──────────────────┘
```

## 4. Public surface (exactly four)

```text
LoyaltyRewardsEngine
├── earn_points(order_amount, tier)  → Integer   (public)
├── tier_for(lifetime_points)        → String    (public)
├── redeem_value(points)             → Float     (public)
├── redeemable?(points, order_amount)→ Boolean   (public)
├── multiplier_for(tier)             → Float     (private_class_method — hidden from Vision)
├── POINT_VALUE                      → Float     (private_constant     — hidden from Vision)
└── MIN_REDEEM_POINTS                → Integer   (private_constant     — hidden from Vision)
```

Graftcode's analyzer (GMA) reads the source AST: it lists every `def self.` and
every `CONST = <literal>`, regardless of Ruby visibility. The helper is therefore
declared with `define_singleton_method` and the two numeric constants with
`const_set`, both marked private at the Ruby level, so the analyzed model contains
**four static methods and zero static fields**. The Minitest suite asserts this
invariant.

## 5. Test path

```text
Dockerfile.test
  FROM ruby:3.3-bookworm
  COPY . /usr/app/
  RUN bundle install
  RUN bundle exec ruby -Ilib -Itest test/test_loyalty_rewards_engine.rb   # build fails if a test fails
```

## 6. Stable registry URL

```text
without --projectKey                       with --projectKey + --gatewayName
────────────────────                       ──────────────────────────────────
random `__free` URL each run               project registered at portal.graftcode.com
no portal entry                            gateway listed at gateways.graftcode.com
                                           permanent registry URL → `gem install` never changes
```

`--gatewayName loyalty-rewards-engine` makes the gateway **find-or-create**, so
the registry address is derived from the Project ID and stays the same on every
redeploy. Captured:

```text
Project ID          019eb6e2-ef80-7ea0-a331-25e430c3b2e1
Gateway name        loyalty-rewards-engine
Registry URL        https://grft.dev/019eb6e2-ef80-7ea0-a331-25e430c3b2e1__graftcode
gem install         graft-rubygems-loyalty-rewards-engine -v "1.0.0" --source <Registry URL>
```

Because consumers resolve the Graft through this permanent address, the
`gem install` command captured from Vision stays valid across redeploys.
