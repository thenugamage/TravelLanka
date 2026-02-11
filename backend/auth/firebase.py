"""
Firebase Authentication Integration.
Handles Firebase Admin SDK initialization and token verification.
"""
import os
from typing import Optional, Dict, Any
import firebase_admin
from firebase_admin import credentials, auth
from fastapi import HTTPException, status

from config import settings


class FirebaseAuth:
    """
    Firebase Authentication handler.
    Manages Firebase Admin SDK and token verification.
    """
    
    _initialized = False
    
    @classmethod
    def initialize(cls):
        """
        Initialize Firebase Admin SDK.
        Called once on application startup.
        
        ACADEMIC NOTE: Firebase Admin SDK allows backend to verify tokens
        issued by Firebase Authentication on the client side.
        """
        if cls._initialized:
            return
        
        try:
            # Check if credentials file exists
            if not os.path.exists(settings.FIREBASE_CREDENTIALS_PATH):
                print(f"WARNING: Firebase credentials file not found at {settings.FIREBASE_CREDENTIALS_PATH}")
                print("For development: Authentication will be simulated")
                print("For production: Add your firebase-credentials.json file")
                cls._initialized = False
                return
            
            # Initialize Firebase Admin SDK
            cred = credentials.Certificate(settings.FIREBASE_CREDENTIALS_PATH)
            firebase_admin.initialize_app(cred)
            cls._initialized = True
            print("✅ Firebase Admin SDK initialized successfully")
            
        except Exception as e:
            print(f"⚠️ Firebase initialization failed: {e}")
            print("Running in development mode without Firebase")
            cls._initialized = False
    
    @classmethod
    def verify_token(cls, id_token: str) -> Dict[str, Any]:
        """
        Verify Firebase ID token and extract user information.
        
        Args:
            id_token: Firebase ID token from Authorization header
        
        Returns:
            Dictionary with user claims (uid, email, etc.)
        
        Raises:
            HTTPException: If token is invalid
        
        ACADEMIC NOTE: This method validates the JWT token signed by Firebase.
        In production, this prevents unauthorized access. In development without
        Firebase setup, we simulate validation for testing purposes.
        """
        if not cls._initialized:
            # Development mode: Simulate token verification
            # Format: "dev_user_<firebase_uid>"
            if id_token.startswith("dev_user_"):
                firebase_uid = id_token.replace("dev_user_", "")
                return {
                    "uid": firebase_uid,
                    "email": f"{firebase_uid}@dev.local",
                    "name": f"Dev User {firebase_uid}"
                }
            else:
                raise HTTPException(
                    status_code=status.HTTP_401_UNAUTHORIZED,
                    detail="Firebase not initialized and invalid dev token format. Use 'dev_user_<uid>' for testing."
                )
        
        try:
            # Verify the Firebase ID token
            decoded_token = auth.verify_id_token(id_token)
            return decoded_token
            
        except auth.InvalidIdTokenError:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid authentication token"
            )
        except auth.ExpiredIdTokenError:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Authentication token has expired"
            )
        except auth.RevokedIdTokenError:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Authentication token has been revoked"
            )
        except Exception as e:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail=f"Token verification failed: {str(e)}"
            )
    
    @classmethod
    def get_user_by_uid(cls, firebase_uid: str) -> Optional[Dict[str, Any]]:
        """
        Get Firebase user information by UID.
        
        Args:
            firebase_uid: Firebase user ID
        
        Returns:
            User information dictionary or None
        """
        if not cls._initialized:
            return None
        
        try:
            user = auth.get_user(firebase_uid)
            return {
                "uid": user.uid,
                "email": user.email,
                "display_name": user.display_name,
                "photo_url": user.photo_url,
                "email_verified": user.email_verified
            }
        except Exception:
            return None


# Global instance
firebase_auth = FirebaseAuth()
