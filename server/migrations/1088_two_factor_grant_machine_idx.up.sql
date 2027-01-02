-- MUL-12743: turning off a machine's two-step verification ends every grant
-- given for it, and account deletion removes the grants for a person's
-- machines. Neither names who gave a grant, which idx_two_factor_grant_user
-- starts with, so both read the whole table, and expired grants are kept.
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_two_factor_grant_machine
    ON two_factor_grant (owner_id, target_id, target_type);
