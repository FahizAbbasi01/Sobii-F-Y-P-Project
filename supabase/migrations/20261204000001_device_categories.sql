-- Device categories: every device with a SIM slot has an IMEI, not only smartphones.
create type device_category as enum ('smartphone', 'tablet', 'smartwatch', 'keypad');

alter table devices add column category device_category not null default 'smartphone';

create index devices_category_idx on devices (category);
