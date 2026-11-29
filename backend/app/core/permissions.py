"""Auth0 RBAC permissions the API understands.

Each value must exist with exactly the same name under the Auth0 API's
"Permissions" tab, and be given to a role (for example "Ajuntament staff").
"""

from enum import StrEnum


class Permission(StrEnum):
    # Change any report's status (open → in_progress → resolved) and moderate content.
    REPORTS_MODERATE = "reports:moderate"
    # Shop staff: mark a customer's reward voucher as used.
    VOUCHERS_VALIDATE = "vouchers:validate"
