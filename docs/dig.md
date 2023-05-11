# Dig

## Description

Dig manages A and IN CNAME, others types will displays "Unknown".

If a record found is a IN A, it wilk displays the IP.

TTL is not displayed.

DNS protocol can answer with compression byte. This version of dig does not manage this case, and will display an error.

## Usage

dig hostname

## Example

```bash
/#dig www.oric.org
```
