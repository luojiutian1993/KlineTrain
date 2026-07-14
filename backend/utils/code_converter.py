def jq_to_ts_code(jq_code: str) -> str:
    parts = jq_code.split('.')
    if len(parts) == 2:
        ts_suffix = parts[1].replace('XSHG', 'SH').replace('XSHE', 'SZ')
        return f"{parts[0]}.{ts_suffix}"
    return jq_code


def ts_to_flutter_code(ts_code: str) -> str:
    parts = ts_code.split('.')
    if len(parts) == 2:
        return f"{parts[1]}{parts[0]}"
    return ts_code


def flutter_to_ts_code(flutter_code: str) -> str:
    if len(flutter_code) >= 2:
        suffix = flutter_code[:2]
        code = flutter_code[2:]
        if suffix == 'SH':
            return f"{code}.SH"
        elif suffix == 'SZ':
            return f"{code}.SZ"
    return flutter_code
