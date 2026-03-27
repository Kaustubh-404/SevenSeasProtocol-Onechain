"use client";

import { useState, useEffect, useRef } from "react";
import { Logo } from "./Logo";
import { Modal } from "./Modal";
import Button from "./Button";
import { ConnectButton } from "@onelabs/dapp-kit";
import { useOneChain } from "../libs/hooks/useOneChain";
import { AccountCreationModal } from "./AccountCreationModal";
import { usePlayer } from "../libs/providers/player-provider";
import Image from "next/image";

export const WelcomeScreen = () => {
  const { isConnected, address } = useOneChain();
  const { playerAccount, isLoading: playerLoading, forceRefresh } = usePlayer();
  const [isLoading, setIsLoading] = useState(false);
  const [showModal, setShowModal] = useState(false);
  const [loginError, setLoginError] = useState<string | null>(null);
  const [showAccountCreation, setShowAccountCreation] = useState(false);
  const [isRecheckingAccount, setIsRecheckingAccount] = useState(false);
  const [isMusicPlaying, setIsMusicPlaying] = useState(false);

  // Audio ref for background music
  const audioRef = useRef<HTMLAudioElement>(null);

  // Determine if user has account based on playerAccount from provider
  const hasAccount = playerAccount !== null;

  // Determine when to show the modal
  useEffect(() => {
    if (!isConnected) {
      setShowModal(true);
    } else if (!hasAccount && !playerLoading) {
      setShowModal(true);
    } else if (hasAccount) {
      setShowModal(false);
    }
  }, [isConnected, hasAccount, playerLoading]);

  // Handle background music when modal shows/hides
  useEffect(() => {
    const audio = audioRef.current;
    if (!audio) return;

    if (showModal) {
      const playMusic = async () => {
        try {
          await audio.play();
          setIsMusicPlaying(true);
        } catch (error) {
          console.log("Auto-play prevented by browser policy:", error);
          setIsMusicPlaying(false);
        }
      };
      playMusic();
    } else {
      audio.pause();
      audio.currentTime = 0;
      setIsMusicPlaying(false);
    }
  }, [showModal]);

  // Add click handler to play music when modal is showing
  useEffect(() => {
    if (!showModal) return;

    const handleClick = () => {
      const audio = audioRef.current;
      if (!audio || isMusicPlaying) return;

      audio.play().then(() => {
        setIsMusicPlaying(true);
      }).catch((error) => {
        console.error("Failed to play music on click:", error);
      });
    };

    document.addEventListener('click', handleClick);

    return () => {
      document.removeEventListener('click', handleClick);
    };
  }, [showModal, isMusicPlaying]);

  // Cleanup audio on unmount
  useEffect(() => {
    const audio = audioRef.current;
    return () => {
      if (audio) {
        audio.pause();
        audio.currentTime = 0;
      }
    };
  }, []);

  // Toggle music function
  const toggleMusic = () => {
    const audio = audioRef.current;
    if (!audio) return;

    if (isMusicPlaying) {
      audio.pause();
      setIsMusicPlaying(false);
    } else {
      audio.play().then(() => {
        setIsMusicPlaying(true);
      }).catch((error) => {
        console.error("Failed to play music:", error);
      });
    }
  };

  const handleLogin = async () => {
    if (!isConnected || !address) {
      setLoginError("Please connect your wallet first.");
      return;
    }

    setIsLoading(true);
    setLoginError(null);

    try {
      if (playerAccount) {
        console.log("Account found:", {
          boatName: playerAccount.boatName,
          isPirate: playerAccount.isPirate,
          gold: playerAccount.gold,
          hp: playerAccount.hp,
          location: playerAccount.location
        });

        alert(`Welcome back, ${playerAccount.boatName}! Proceeding to game...`);
        setShowModal(false);
      } else {
        setLoginError("Oops! No account found for this wallet. Please create an account first.");
      }
    } catch (error) {
      console.error("Login error:", error);
      setLoginError("Failed to check account. Please try again.");
    } finally {
      setIsLoading(false);
    }
  };

  const handleCreateAccount = () => {
    setShowAccountCreation(true);
  };

  const handleAccountCreated = () => {
    setShowAccountCreation(false);
    setIsRecheckingAccount(true);
    setTimeout(() => {
      forceRefresh();
    }, 2000);
  };

  // Render different content based on connection status
  const renderContent = () => {
    if (!isConnected) {
      return {
        title: "Welcome to Seven Seas Protocol",
        subtitle: "Connect your wallet to start your maritime adventure on OneChain!",
        showLoginButton: true,
        showCreateButton: false,
        showConnectPrompt: false
      };
    }

    if (playerLoading && isConnected) {
      return {
        title: "Welcome to Seven Seas Protocol",
        subtitle: isRecheckingAccount ? "Account created! Verifying on blockchain..." : "Checking your account...",
        showLoginButton: false,
        showCreateButton: false,
        showConnectPrompt: false
      };
    }

    if (hasAccount === false) {
      return {
        title: "Welcome to Seven Seas Protocol",
        subtitle: "A game about exploring, fighting, and upgrading your ship to become the most powerful authority in the seas. Are you ready to set sail, captain?",
        showLoginButton: true,
        showCreateButton: true,
        showConnectPrompt: false
      };
    }

    return {
      title: "Welcome back!",
      subtitle: "Loading your ship...",
      showLoginButton: false,
      showCreateButton: false,
      showConnectPrompt: false
    };
  };

  const content = renderContent();

  return (
    <>
      {/* Background Music Audio Element */}
      <audio
        ref={audioRef}
        src="/songs/s1.mp3"
        loop
        preload="auto"
        style={{ display: 'none' }}
      />

      {showModal && (
        <Modal
          containerClassName="mt-10 md:mt-0 !overflow-visible text-center flex items-center justify-center"
          removeCloseButton
          open={true}
          setOpen={() => {}}
        >

          <Logo className="mt-[-90px]" />
          <h1 className="text-white !text-2xl font-bold mt-5">
            {content.title}
          </h1>
          <p className="text-white text-lg">
            {content.subtitle}
          </p>

          {content.showConnectPrompt && (
            <div className="my-6 p-4 bg-blue-500/20 border border-blue-500 rounded-md">
              <p className="text-blue-300 text-sm">
                Please connect your wallet using the "Connect Wallet" button in the top right corner.
              </p>
            </div>
          )}

          {(content.showLoginButton || content.showCreateButton) && (
            <div className="mt-10 flex gap-2">
              {content.showLoginButton && (
                <>
                  {!isConnected ? (
                    <span className="ui2 hover:scale-105 transition-all duration-100 relative p-3">
                      <ConnectButton />
                    </span>
                  ) : (
                    <Button
                      variant="secondary"
                      onClick={handleLogin}
                      disabled={playerLoading || isLoading}
                    >
                      {isLoading ? "Checking..." : "Login"}
                    </Button>
                  )}
                </>
              )}
              {content.showCreateButton && (
                <Button
                  onClick={handleCreateAccount}
                  disabled={isLoading}
                >
                  Create an Account
                </Button>
              )}
            </div>
          )}
          {loginError && (
            <div className="m-4 p-3 bg-red-500/20 border border-red-500 ">
              <p className="text-red-300 text-sm">{loginError}</p>
            </div>
          )}
          {playerLoading && isConnected && (
            <p className="text-yellow-300 text-sm">
              Loading player data...
            </p>
          )}

          <div className="mb-5 "/>
        </Modal>
      )}

      {showAccountCreation && (
        <AccountCreationModal
          isOpen={showAccountCreation}
          onClose={() => setShowAccountCreation(false)}
          onAccountCreated={handleAccountCreated}
        />
      )}


                {/* Music Control Button */}
                <button
            onClick={toggleMusic}
            className={`absolute ${showModal ? "top-4 right-4" : "top-[40px] right-[220px]"} z-10 p-2 text-white hover:scale-110 transition-transform duration-200`}
            title={isMusicPlaying ? "Mute Music" : "Play Music"}
          >
            {isMusicPlaying ? <Image src="/music_on.gif" alt="Sound" width={40} height={40} /> : <Image src="/music_off.gif" alt="Mute" width={40} height={40} />}
          </button>
          {showModal && <button className="hover:opacity-100 transition-opacity duration-200 text-white opacity-50 absolute text-center  border-white/10 bottom-0 left-0 w-full h-[50px] z-10">
          Made with love and rum on <a href="https://onelabs.cc/" target="_blank" className="text-[hsla(152,100%,62%,1)] !cursor-pointer">OneChain</a>  by <a href="http://github.com/Kaustubh-404/" target="_blank" className="text-[hsla(152,100%,62%,1)] !cursor-pointer">Kaustubh Pardeshi</a>
          </button>}
    </>
  );
};
