# Loyalty Rewards Engine — Ruby, exposed via Graftcode Gateway

A **plain Ruby** loyalty-points service. Four public class methods, no Sinatra,
no Rails, no routes, no controllers, no OpenAPI. Graftcode Gateway analyses the
Ruby module and exposes the public methods as a strongly-typed client any app can
call.

> **Owner:** @Akshat111111

---

## Exposed API — `LoyaltyRewardsEngine`

Exactly four **public class methods** (Ruby `snake_case`). Every helper is a
`private_class_method` and the numeric rule constants are declared privately, so
Vision shows precisely these four methods and nothing else. See
[`screenshots/vision-methods.png`](screenshots/vision-methods.png).

| Method | Signature | Returns |
| --- | --- | --- |
| `earn_points` | `earn_points(order_amount, tier)` | `Integer` |
| `tier_for` | `tier_for(lifetime_points)` | `String` |
| `redeem_value` | `redeem_value(points)` | `Float` |
| `redeemable?` | `redeemable?(points, order_amount)` | `Boolean` |

### Rules

- **Tiers** (lifetime points): `Bronze >= 0`, `Silver >= 1000`, `Gold >= 5000`,
  `Platinum >= 20000`.
- **Earn multipliers**: Bronze ×1.0, Silver ×1.5, Gold ×2.0, Platinum ×3.0
  (unknown tier falls back to Bronze). Result is rounded to a whole point.
- **Point value**: `1 point = 0.01`; `redeem_value` is rounded to cents.
- **Redeemable**: `points >= 100` **and** `redeem_value(points) <= order_amount`.

Worked request/response pairs live in [`examples/`](examples/README.md).

---

## Vision screenshots

Graftcode Vision is the live introspection UI served by the gateway. The
screenshots below prove the exposed surface and let you see each method run.

### Public surface (exactly four methods)

The expanded tree view below is the primary evidence: `LoyaltyRewardsEngine`
exposes only the four public class methods plus the implicit constructor. The
private helper `multiplier_for` and the private constants `POINT_VALUE` /
`MIN_REDEEM_POINTS` are not shown.

<img src="screenshots/vision-methods.png" alt="Graftcode Vision — method tree (exactly four methods)" width="900"/>

The collapsed overview panel lists the same members:

<img src="screenshots/Graftcode%20Vision%20portal.png" alt="Graftcode Vision — public surface" width="900"/>

### Case 1 — `earn_points(order_amount, tier)`

Points earned for an order, scaled by the customer's tier multiplier and rounded
to a whole point. Here `order_amount = 100`, `tier = 1` (a numeric tier falls
back to the Bronze multiplier of ×1.0) → `100`.

<img src="screenshots/GV%201.png" alt="earn_points" width="900"/>

### Case 2 — `tier_for(lifetime_points)`

Maps a lifetime point balance to its tier name. `lifetime_points = 100` is below
the Silver threshold (1 000), so the result is `Bronze`.

<img src="screenshots/GV%202.png" alt="tier_for" width="900"/>

### Case 3 — `redeem_value(points)`

Currency value of a point balance at `1 point = 0.01`, rounded to cents.
`points = 50` → `0.5`.

<img src="screenshots/GV%203.png" alt="redeem_value" width="900"/>

### Case 4 — `redeemable?(points, order_amount)`

Whether a redemption is allowed: `points >= 100` **and**
`redeem_value(points) <= order_amount`. With `points = 50` the minimum balance is
not met, so the result is `false`.

<img src="screenshots/GV%204.png" alt="redeemable?" width="900"/>

---

## Run it

Docker is the only requirement to build and host the service.

```bash
# 1. Run the automated tests (they execute during the image build)
docker build -f Dockerfile.test -t loyalty-rewards-engine:test .

# 2. Start the gateway (WebSocket + Vision) on http://localhost:8080
docker compose up --build
```

Open **Graftcode Vision** at <http://localhost:8080/GV> — you will see the four
methods with their parameter and return types, plus a **Try it out** button and
the RubyGems install command.

Local endpoints (container `80` → host `8080`):

| URL | Purpose |
| --- | --- |
| `ws://localhost:8080/ws` | WebSocket endpoint the Graft client connects to |
| `http://localhost:8080/GV` | Graftcode Vision UI |
| `http://localhost:8080/status` | Gateway status |

---

## Publish with a Project Key (stable registry URL)

Locally everything works without a key. To register the service under your
project on the portal and get a **stable registry URL**, run the gateway with
your Project Key (create one at <https://portal.graftcode.com/>) and a fixed
`--gatewayName`:

```bash
$env:GRAFTCODE_PROJECT_KEY="YOUR_PROJECT_KEY"   # PowerShell
docker compose up --build                       # after uncommenting the command:/environment: block
```

Or run the image directly:

```bash
docker run -p 8080:80 loyalty-rewards-engine:local \
  gg . --runtime ruby --gatewayName loyalty-rewards-engine --projectKey YOUR_PROJECT_KEY
```

The gateway then appears at <https://gateways.graftcode.com/>.

<img src="screenshots/Graftcode%20portal%20deployed.png" alt="Graftcode portal — gateway registered" width="900"/>

> **Captured with `--projectKey`** (Project ID `019eb6e2-ef80-7ea0-a331-25e430c3b2e1`)
> - Gateway name: **loyalty-rewards-engine**
> - Stable registry URL: `https://grft.dev/019eb6e2-ef80-7ea0-a331-25e430c3b2e1__graftcode`
> - Graft gem: `graft-rubygems-loyalty-rewards-engine` v`1.0.0`
> - `--gatewayName` (find-or-create) keeps this URL identical on redeploy, so the
>   `gem install` command never changes.

---

## Call it from another app (RubyGems consumer)

1. In Vision → **RubyGems**, copy the generated `gem install ...` command and run it:

```bash
gem install graft-rubygems-loyalty-rewards-engine -v "1.0.0" \
  --source https://grft.dev/019eb6e2-ef80-7ea0-a331-25e430c3b2e1__graftcode
```

2. Set the host **before the first call**:

```ruby
require "graft_rubygems_loyalty_rewards_engine"

GraftConfig.host = "ws://localhost:8080/ws"   # set BEFORE the first call

puts LoyaltyRewardsEngine.earn_points(100.0, "Gold")   # => 200
puts LoyaltyRewardsEngine.tier_for(12_500)             # => Gold
puts LoyaltyRewardsEngine.redeem_value(1_234)          # => 12.34
puts LoyaltyRewardsEngine.redeemable(1_000, 100.0)     # => true  (server method: redeemable?)
```

> The generated client method for the server-side `redeemable?` is `redeemable`
> (the trailing `?` is dropped when the name crosses the wire).

A complete runnable consumer is in
[`examples/ruby_consumer/`](examples/ruby_consumer/consumer.rb).

### Verified output

Running `ruby examples/ruby_consumer/consumer.rb` against the running gateway
returns output **identical to Vision**:

```text
earn_points(100.0, "Gold")  = 200
tier_for(12500)            = Gold
redeem_value(1234)         = 12.34
redeemable?(1000, 100.0)   = true
```

Because the registry URL is stable, **the install command does not change after
a redeploy**.

---

## Project layout

```
.
├── loyalty-rewards-engine.gemspec   # gem metadata (name, version, lib files)
├── Gemfile                          # gemspec + minitest
├── lib/
│   └── loyalty_rewards_engine.rb    # the four public class methods
├── test/
│   └── test_loyalty_rewards_engine.rb
├── examples/
│   ├── README.md                    # request / response pairs
│   └── ruby_consumer/               # generated-gem consumer (Gemfile + consumer.rb)
├── Dockerfile                       # ruby:3.3-bookworm + gg, CMD gg . --runtime ruby
├── Dockerfile.test                  # runs Minitest during the build
├── docker-compose.yml               # 8080:80 + commented --projectKey/--gatewayName block
├── screenshots/
│   ├── vision-methods.png              # expanded tree: the four methods
│   ├── Graftcode Vision portal.png     # method-list overview (4 methods)
│   ├── GV 1.png – GV 4.png            # Try it out for each method
│   ├── Graftcode portal deployed.png  # gateways.graftcode.com entry
│   └── vision-text.txt                 # rendered Vision text (evidence)
├── architecture.md
└── README.md
```

## Acceptance criteria

- [x] Exactly the four public class methods appear in Vision
      (`earn_points`, `tier_for`, `redeem_value`, `redeemable?`) — see
      [`screenshots/vision-methods.png`](screenshots/vision-methods.png); also
      enforced by `test_exactly_four_public_class_methods_are_exposed`.
- [x] Service starts with `--projectKey` (Project ID
      `019eb6e2-ef80-7ea0-a331-25e430c3b2e1`) and registers in the portal as
      gateway **loyalty-rewards-engine**.
- [x] The generated gem installs and the Ruby consumer returns output identical
      to Vision: `200`, `Gold`, `12.34`, `true`.
- [x] The consumer's install command is unchanged after a redeploy — the registry
      URL `https://grft.dev/019eb6e2-ef80-7ea0-a331-25e430c3b2e1__graftcode` was
      captured identically on two consecutive runs.

---

Reference: [Graftcode — Expose a Ruby backend](https://docs.graftcode.com/quick-start/expose-backend/ruby)
