# frozen_string_literal: true

# RubyGems consumer for the Loyalty Rewards Engine Graft.
#
# Prerequisites
#   1. The gateway is running locally:  docker compose up   (serves ws://localhost:8080/ws)
#   2. Install the generated Graft gem from the stable registry URL:
#
#        gem install graft-rubygems-loyalty-rewards-engine -v "1.0.0" \
#          --source https://grft.dev/019eb6e2-ef80-7ea0-a331-25e430c3b2e1__graftcode
#
#      (or run `bundle install` using the Gemfile in this folder)
#   3. Run this script:  ruby consumer.rb
#
# The install command is stable: run the gateway with `--gatewayName` (and
# `--projectKey` for the portal) and the same registry URL is returned on every
# redeploy, so this command never changes.

require "graft_rubygems_loyalty_rewards_engine"

# Point the generated Graft client at the gateway WebSocket endpoint.
# This MUST be set before the first call.
GraftConfig.host = "ws://localhost:8080/ws"

engine = LoyaltyRewardsEngine

points = engine.earn_points(100.0, "Gold")
tier   = engine.tier_for(12_500)
value  = engine.redeem_value(1_234)
ok     = engine.redeemable(1_000, 100.0) # server method: redeemable?

puts "earn_points(100.0, \"Gold\")  = #{points}"
puts "tier_for(12500)            = #{tier}"
puts "redeem_value(1234)         = #{value}"
puts "redeemable?(1000, 100.0)   = #{ok}"

# Expected output (identical to Vision):
#   earn_points(100.0, "Gold")  = 200
#   tier_for(12500)            = Gold
#   redeem_value(1234)         = 12.34
#   redeemable?(1000, 100.0)   = true
