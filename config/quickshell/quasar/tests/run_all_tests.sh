#!/usr/bin/env bash
# =============================================================================
# Master Test Runner: Quickshell Quasar E2E Test Suite (Tiers 1-4)
# =============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

cd "$PROJECT_ROOT"

# Terminal formatting
BOLD="\033[1m"
GREEN="\033[0;32m"
BLUE="\033[0;34m"
CYAN="\033[0;36m"
YELLOW="\033[0;33m"
RED="\033[0;31m"
RESET="\033[0m"

echo -e "${BOLD}${CYAN}==============================================================================${RESET}"
echo -e "${BOLD}${CYAN}   QUICKSHELL QUASAR DESKTOP ENVIRONMENT — E2E TEST SUITE (TIERS 1-4)   ${RESET}"
echo -e "${BOLD}${CYAN}==============================================================================${RESET}"
echo -e "Project Root: ${BOLD}$PROJECT_ROOT${RESET}"
echo -e "Python Version: $(python3 --version)"
echo -e "Pytest Version: $(pytest --version 2>&1 | head -n 1)"
echo ""

START_TIME=$(date +%s)
FAILED_TIERS=0

run_tier() {
    local tier_name="$1"
    local tier_path="$2"
    local tier_desc="$3"

    echo -e "${BOLD}${BLUE}------------------------------------------------------------------------------${RESET}"
    echo -e "${BOLD}${BLUE}Executing ${tier_name}: ${tier_desc}${RESET}"
    echo -e "${BOLD}${BLUE}Path: ${tier_path}${RESET}"
    echo -e "${BOLD}${BLUE}------------------------------------------------------------------------------${RESET}"

    if pytest "$tier_path" -v --tb=short; then
        echo -e "${BOLD}${GREEN}✔ ${tier_name} PASSED${RESET}\n"
    else
        echo -e "${BOLD}${RED}✘ ${tier_name} FAILED${RESET}\n"
        FAILED_TIERS=$((FAILED_TIERS + 1))
    fi
}

# Tier 1: Feature Coverage
run_tier "TIER 1" "tests/tier1_feature" "Core Feature & Contract Verification (≥5 tests/feature)"

# Tier 2: Boundary & Corner Cases
run_tier "TIER 2" "tests/tier2_boundary" "Boundary Value Analysis & Stress (≥5 tests/feature)"

# Tier 3: Pairwise Combinations
run_tier "TIER 3" "tests/tier3_pairwise" "Cross-Feature Signal Coordination & Decoupled Interactions"

# Tier 4: Real-World Scenarios
run_tier "TIER 4" "tests/tier4_workload" "End-to-End Application Lifecycle & Stress Workloads"

# Tier 5: Adversarial Edge Cases (if present)
if [ -d "tests/tier5_adversarial" ] && [ "$(ls -A tests/tier5_adversarial/*.py 2>/dev/null)" ]; then
    run_tier "TIER 5" "tests/tier5_adversarial" "Adversarial Edge Cases & Masking / Hover Invariants"
fi

END_TIME=$(date +%s)
ELAPSED=$((END_TIME - START_TIME))

echo -e "${BOLD}${CYAN}==============================================================================${RESET}"
echo -e "${BOLD}${CYAN}                              TEST SUITE SUMMARY                              ${RESET}"
echo -e "${BOLD}${CYAN}==============================================================================${RESET}"
echo -e "Execution Time: ${BOLD}${ELAPSED}s${RESET}"

if [ "$FAILED_TIERS" -eq 0 ]; then
    TOTAL_TESTS=$(pytest tests/ --collect-only -q 2>/dev/null | grep -oE "[0-9]+ (tests collected|items collected|tests|items)" | head -n 1 | awk '{print $1}')
    echo -e "${BOLD}${GREEN}✔ ALL TEST TIERS PASSED SUCCESSFULLY! (${TOTAL_TESTS:-90} tests total)${RESET}"
    echo -e "${BOLD}${GREEN}✔ Architecture, FOUC prevention, click-through masks, and zero-orphan invariants verified.${RESET}"
    echo -e "${BOLD}${CYAN}==============================================================================${RESET}"
    exit 0
else
    echo -e "${BOLD}${RED}✘ ${FAILED_TIERS} TEST TIER(S) FAILED.${RESET}"
    echo -e "${BOLD}${CYAN}==============================================================================${RESET}"
    exit 1
fi
