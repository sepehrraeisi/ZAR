"""E2-B5 — comparator negative controls for manufactured semantic fidelity.

Exercises the actual `_semantic_for_cross_engine` / `_projection_cross_match` /
`same` path used by pocketbase_manufactured_b5_parity_test — not a second helper.
"""

from __future__ import annotations

import copy
import json
from pathlib import Path

from pocketbase_accounting_e1_c5_parity_test import same
from pocketbase_manufactured_b5_parity_test import (
    _projection_cross_match,
    _semantic_for_cross_engine,
)

ROOT = Path(__file__).resolve().parents[2]


def _base_semantic() -> dict:
    return {
        "events": [
            {
                "step": "agr-1",
                "type": "tradeAgreement",
                "effectiveAt": "2026-06-02T10:00:00.000Z",
            },
            {
                "step": "dlv-1",
                "type": "delivery",
                "effectiveAt": "2026-06-02T10:05:00.000Z",
            },
            {
                "step": "sret-1",
                "type": "saleReturn",
                "effectiveAt": "2026-06-03T10:00:00.000Z",
            },
        ],
        "journals": [
            {
                "step": "dlv-1",
                "effectiveAt": "2026-06-02T10:05:00.000Z",
                "status": "posted",
                "lines": [
                    {
                        "role": "cogs",
                        "debit": "9000000",
                        "credit": "0",
                        "person": "",
                        "cashbox": "",
                    },
                    {
                        "role": "inventory_gold",
                        "debit": "0",
                        "credit": "9000000",
                        "person": "",
                        "cashbox": "",
                    },
                    {
                        "role": "ar_control",
                        "debit": "11000000",
                        "credit": "0",
                        "person": "cust-A",
                        "cashbox": "",
                    },
                    {
                        "role": "revenue_sales",
                        "debit": "0",
                        "credit": "11000000",
                        "person": "cust-A",
                        "cashbox": "",
                    },
                ],
            }
        ],
        "movements": [
            {
                "step": "dlv-1",
                "cashbox": "main",
                "asset": "mgold:piece:pJ",
                "quantity": "-6.000",
                "ownership": "owned",
                "effectiveAt": "2026-06-02T10:05:00.000Z",
            }
        ],
        "obligations": [
            {
                "creationStep": "agr-1",
                "kind": "executoryTrade",
                "direction": "deliver",
                "asset": "mgold:piece:pJ",
                "original": "6.000",
                "remaining": "0",
                "person": "cust-A",
                "tradeId": "SELL-J",
                "openedAt": "2026-06-02T10:00:00.000Z",
                "open": False,
                "ref": "agr-1|executoryTrade|deliver|mgold:piece:pJ|cust-A|SELL-J|6.000",
            }
        ],
        "fulfilments": [
            {
                "eventStep": "dlv-1",
                "obligationRef": "agr-1|executoryTrade|deliver|mgold:piece:pJ|cust-A|SELL-J|6.000",
                "kind": "executoryTrade",
                "direction": "deliver",
                "asset": "mgold:piece:pJ",
                "person": "cust-A",
                "tradeId": "SELL-J",
                "openedAt": "2026-06-02T10:00:00.000Z",
                "original": "6.000",
                "quantity": "6.000",
                "effectiveAt": "2026-06-02T10:05:00.000Z",
            }
        ],
        "layers": [
            {
                "asset": "mgold:piece:pJ",
                "quantity": "6.000",
                "carrying": "9000000",
                "acquisitionStep": "dlv-buy",
            }
        ],
        "receipts": [
            {"step": "agr-1", "replayed": False},
            {"step": "dlv-1", "replayed": False},
            {"step": "sret-1", "replayed": False},
        ],
        "links": {
            "returns": [{"step": "sret-1", "originalStep": "dlv-1"}],
            "reversals": [],
        },
    }


def _assert_differs(left: dict, right: dict, label: str) -> None:
    a = _semantic_for_cross_engine(left)
    b = _semantic_for_cross_engine(right)
    if same(a, b):
        raise AssertionError(
            f"{label}: comparator incorrectly treated mutated semantic as equal\n"
            f"left={json.dumps(a, indent=2)}\nright={json.dumps(b, indent=2)}"
        )


def main() -> int:
    base = _base_semantic()
    twin = copy.deepcopy(base)
    assert same(
        _semantic_for_cross_engine(base), _semantic_for_cross_engine(twin)
    ), "identical semantics must match after canonicalization"

    # 1. Person attribution
    mutated = copy.deepcopy(base)
    mutated["journals"][0]["lines"][2]["person"] = "cust-OTHER"
    mutated["obligations"][0]["person"] = "cust-OTHER"
    mutated["fulfilments"][0]["person"] = "cust-OTHER"
    _assert_differs(base, mutated, "person attribution")

    # 2. Cashbox attribution
    mutated = copy.deepcopy(base)
    mutated["movements"][0]["cashbox"] = "vault-B"
    _assert_differs(base, mutated, "cashbox attribution")

    # 3. Original return / acquisition reference
    mutated = copy.deepcopy(base)
    mutated["links"]["returns"][0]["originalStep"] = "agr-1"
    _assert_differs(base, mutated, "original return event")
    mutated = copy.deepcopy(base)
    mutated["layers"][0]["acquisitionStep"] = "other-acq"
    # acquisitionStep not in events → stays literal; still must differ
    _assert_differs(base, mutated, "acquisition reference")

    # 4. Effective date
    mutated = copy.deepcopy(base)
    mutated["events"][1]["effectiveAt"] = "2026-06-02T11:00:00.000Z"
    mutated["journals"][0]["effectiveAt"] = "2026-06-02T11:00:00.000Z"
    mutated["movements"][0]["effectiveAt"] = "2026-06-02T11:00:00.000Z"
    mutated["fulfilments"][0]["effectiveAt"] = "2026-06-02T11:00:00.000Z"
    _assert_differs(base, mutated, "effective date")

    # 5. Missing mandatory projection field
    left = {"revenue": "100", "cogs": "80", "grossProfit": "20"}
    right = {"revenue": "100", "cogs": "80"}
    if _projection_cross_match(
        left, right, mandatory_keys=["revenue", "cogs", "grossProfit"]
    ):
        raise AssertionError("missing mandatory projection field must fail")

    # 6. Additional unexplained cost layer
    mutated = copy.deepcopy(base)
    mutated["layers"].append(
        {
            "asset": "mgold:piece:pExtra",
            "quantity": "1.000",
            "carrying": "1000",
            "acquisitionStep": "ghost",
        }
    )
    _assert_differs(base, mutated, "additional unexplained cost layer")

    print(
        "PASS manufactured B5 semantic negative controls "
        "(person/cashbox/return/acquisition/effectiveAt/missingField/extraLayer)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
