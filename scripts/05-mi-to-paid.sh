#!/usr/bin/env bash
# Multi-DB link PUT returned InternalServerError on the Freemium (free offer) instance, even for a bogus partner.
# Isolation step: convert the instance to the regular (paid) pricing model, same GP/GPv2 4 vCore SKU, and retry.
set -euo pipefail
. "$(dirname "$0")/env.sh"
az sql mi update -g "$RG" -n "$MI_NAME" --pricing-model Regular --gpv2 true -o json | grep -E '"(pricingModel|state|vCores|isGeneralPurposeV2)"'
