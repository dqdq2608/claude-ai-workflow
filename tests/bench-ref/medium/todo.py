def add(items, title):
    item = {"id": len(items) + 1, "title": title, "done": False}
    items.append(item)
    return item


def format_item(item):
    box = "x" if item.get("done") else " "
    return f"{item['id']}. [{box}] {item['title']}"
