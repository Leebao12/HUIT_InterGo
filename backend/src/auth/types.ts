export interface FirebaseIdentity {
  uid: string;
  email: string;
}

export interface FirebaseTokenVerifier {
  verify(token: string): Promise<FirebaseIdentity>;
}

export type AuthenticatedUser = {
  id: string;
  firebaseUid: string;
  email: string;
  displayName: string;
  role: 'CANDIDATE' | 'RECRUITER' | 'ADMIN';
  status: 'ACTIVE' | 'LOCKED' | 'DISABLED';
  emailVerifiedAt?: Date | null;
};

declare global {
  namespace Express {
    interface Request {
      firebaseIdentity?: FirebaseIdentity;
      authenticatedUser?: AuthenticatedUser;
    }
  }
}
