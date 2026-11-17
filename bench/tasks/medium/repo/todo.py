def add(items, title):
    item = {"id": len(items) + 1, "title": title}
    items.append(item)
    return item


def format_item(item):
    return f"{item['id']}. {item['title']}"
