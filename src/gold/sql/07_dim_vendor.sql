-- Vendors with a compliance flag for restricted statuses.
SELECT
    vendor_account,
    vendor_name,
    vendor_type,
    country,
    status,
    status IN ({restricted_vendor_statuses}) AS is_restricted
FROM {catalog}.silver.vendor
