# Supabase Database Schema

This document provides the SQL schema and RLS (Row Level Security) policies for the **Wi-Fi Security Auditor** application.

## Tables

### 1. `devices`
Stores information about discovered network devices.

| Column | Type | Description |
| :--- | :--- | :--- |
| `id` | `uuid` | Primary Key (Default: `uuid_generate_v4()`) |
| `user_id` | `uuid` | Reference to `auth.users` |
| `ip_address` | `text` | The IP address of the device |
| `device_name` | `text` | User-defined or discovered name (Optional) |
| `is_trusted` | `boolean` | Whether the user trusts this device (Default: `false`) |
| `last_seen` | `timestamp with time zone` | When the device was last detected |
| `mac_address` | `text` | The hardware MAC address (if available) |
| `open_ports` | `int[]` | Array of open ports discovered |
| `device_type` | `text` | Classified type of device |
| `scan_id` | `uuid` | Reference to the scan session |

### 2. `scans`
Stores the history of network scans.

| Column | Type | Description |
| :--- | :--- | :--- |
| `id` | `uuid` | Primary Key (Default: `uuid_generate_v4()`) |
| `user_id` | `uuid` | Reference to `auth.users` |
| `scan_time` | `timestamp with time zone` | When the scan was performed |
| `total_devices` | `int` | Number of devices found during the scan |
| `location` | `text` | GPS or human-readable location |
| `scan_name` | `text` | User-defined name for the scan |
| `risk_score` | `int` | Security score calculated for the scan (0-100) |
| `latitude` | `float8` | GPS latitude |
| `longitude` | `float8` | GPS longitude |

---

## SQL Setup Script

Copy and paste the following into the **Supabase SQL Editor** to initialize your database.

```sql
-- 1. Create the 'scans' table first (since devices reference it)
create table public.scans (
  id uuid default uuid_generate_v4() primary key,
  user_id uuid references auth.users(id) on delete cascade not null,
  scan_time timestamp with time zone default now(),
  total_devices int not null,
  location text,
  scan_name text,
  risk_score int default 100,
  latitude float8,
  longitude float8
);

-- 2. Create the 'devices' table
create table public.devices (
  id uuid default uuid_generate_v4() primary key,
  user_id uuid references auth.users(id) on delete cascade not null,
  ip_address text not null,
  mac_address text,
  device_name text,
  is_trusted boolean default false,
  last_seen timestamp with time zone default now(),
  open_ports int[] default '{}',
  device_type text default 'Generic Device',
  scan_id uuid references public.scans(id) on delete set null,
  
  -- Prevent duplicate IP entries for the same user
  unique(user_id, ip_address)
);

-- 3. Disable Row Level Security (RLS) for simplicity in this demo
alter table public.devices disable row level security;
alter table public.scans disable row level security;

-- 4. Storage Bucket for Avatars
-- Note: You must manually create the 'avatars' bucket in the Supabase Storage UI and set it to public.

---

## Migration: Update Existing Tables
If you already created the tables previously, run these commands to add the missing columns:

```sql
-- Add mac_address to devices
alter table public.devices 
add column if not exists mac_address text;

-- Add risk_score to scans
alter table public.scans 
add column if not exists risk_score int default 100;
```
```
