from app.core.config import Settings


def test_tiger_console_url_is_converted_for_asyncpg():
    settings = Settings(
        database_url="postgres://tsdbadmin:secret@abc.tsdb.cloud.timescale.com:35000/tsdb?sslmode=require"
    )
    assert settings.database_url == (
        "postgresql+asyncpg://tsdbadmin:secret@abc.tsdb.cloud.timescale.com:35000/tsdb?ssl=require"
    )


def test_asyncpg_url_is_left_alone():
    url = "postgresql+asyncpg://user:pw@localhost:5432/app"
    assert Settings(database_url=url).database_url == url


def test_cors_origin_list():
    settings = Settings(database_url="postgresql+asyncpg://u:p@h/d", cors_origins="a.com, b.com,")
    assert settings.cors_origin_list == ["a.com", "b.com"]


def test_anthropic_key_is_optional():
    url = "postgresql+asyncpg://u:p@h/d"
    assert Settings(database_url=url, anthropic_api_key=None).anthropic_api_key is None
    assert Settings(database_url=url, anthropic_api_key="  ").anthropic_api_key is None
    settings = Settings(database_url=url, anthropic_api_key=" sk-ant-test ")
    assert settings.anthropic_api_key == "sk-ant-test"
    assert "sk-ant-test" not in repr(settings)
