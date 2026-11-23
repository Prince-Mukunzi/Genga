"use client"

import { Dashboard } from "@/components/admin/dashboard"
import { LoadingScreen, MessageScreen, SignInScreen } from "@/components/admin/gate"
import { useAdmin } from "@/hooks/use-admin"

export default function Home() {
  const { state, refresh, signIn, signOut } = useAdmin()

  switch (state.kind) {
    case "loading":
      return <LoadingScreen />
    case "signedOut":
      return <SignInScreen onSignIn={signIn} />
    case "denied":
      return (
        <MessageScreen
          title="Not an admin account"
          body={`${state.user.email ?? "This account"} isn't on the admin list.`}
          onSignOut={() => void signOut()}
        />
      )
    case "error":
      return <MessageScreen title="Couldn't load stats" body={state.message} onSignOut={() => void signOut()} />
    case "ready":
      return (
        <Dashboard
          user={state.user}
          overview={state.overview}
          insights={state.insights}
          refreshedAt={state.refreshedAt}
          onRefresh={refresh}
          onSignOut={() => void signOut()}
        />
      )
  }
}
