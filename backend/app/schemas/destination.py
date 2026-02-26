from pydantic import BaseModel

class DestinationOut(BaseModel):
    id: int
    name: str
    region: str
    lat: float
    lng: float
    tags: str

    class Config:
        from_attributes = True