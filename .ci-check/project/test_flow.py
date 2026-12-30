from prefect import flow
from unknown_module import unknown_import

def test_callback(params):
    print(params)
    print(unknown_import)
    def wrapper(*args, **kwargs):
        pass

    return wrapper


@flow(name="test_flow", on_running=[test_callback("hello")])
def test_flow():
    pass
