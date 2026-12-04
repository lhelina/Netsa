import re


def normalize_ethiopian_phone(value: str) -> str:
    compact = re.sub(r"[\s().-]", "", value)
    if compact.startswith("00"):
        compact = "+" + compact[2:]
    if compact.startswith("+"):
        digits = compact[1:]
    else:
        digits = compact

    if digits.startswith("251") and len(digits) == 12:
        normalized = "+" + digits
    elif len(digits) == 10 and digits[0] == "0":
        normalized = "+251" + digits[1:]
    elif len(digits) == 9:
        normalized = "+251" + digits
    else:
        raise ValueError("Use an Ethiopian phone number with country code +251.")

    if not re.fullmatch(r"\+251[1279]\d{8}", normalized):
        raise ValueError("Use an Ethiopian telephone number with a +251 country code.")
    return normalized
